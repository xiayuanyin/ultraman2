import math
from pathlib import Path
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_character_models as base


def build_turtle(scene):
    groups = base.add_joint_groups(scene, base.pose_frames())
    jade = base.make_material("Jade ceramic", "#49978e")
    cream = base.make_material("Cream ceramic", "#e5ccb0")
    rubber = base.make_material("Dark joints", "#344b48", 0.0, 0.74)
    shell = base.make_material("Olive carapace", "#37665f", 0.09, 0.33)
    amber = base.make_material("Amber armor", "#f2a146", emission=0.25)
    core = base.make_material("HeroCore_Turtle", "#73f5e6", emission=1.3)
    eyes = base.make_material("Turtle eyes", "#332822")
    base.add_sphere("Belly", "torso", (0.04, 0.29, 0.03), (0.39, 0.51, 0.43), cream, groups)
    base.add_sphere("Ceramic rim", "torso", (-0.34, 0.25, -0.07), (0.58, 0.67, 0.56), cream, groups, 24, 16)
    base.add_sphere("Ceramic carapace", "torso", (-0.43, 0.27, -0.07), (0.59, 0.66, 0.57), shell, groups, 24, 16)
    base.add_sphere("Neck gasket", "torso", (0.04, 0.70, 0), (0.30, 0.14, 0.30), rubber, groups, 16, 8)
    for level, x in [(0.24, -0.72), (0.55, -0.65), (-0.02, -0.57)]:
        base.add_sphere("Ceramic tile", "torso", (x, level, 0.30), (0.266, 0.222, 0.15), jade, groups, 16, 10)
    base.facet("ShellCharge", "torso",
               [(-0.88, 0.72), (-0.68, 0.96), (-0.43, 0.97), (-0.29, 0.73), (-0.62, 0.61)],
               0.26, 0.21, amber, groups)
    base.add_sphere("Chest light", "torso", (0.30, 0.41, 0.30), (0.095, 0.123, 0.072), core, groups, 8, 5)
    base.add_sphere("Head", "head", (0.08, -0.01, 0.0), (0.44, 0.34, 0.36), jade, groups, 20, 13)
    base.add_sphere("Beak", "head", (0.31, -0.15, 0), (0.32, 0.18, 0.32), cream, groups, 18, 10)
    for side in (-1, 1):
        base.add_sphere("Eye socket", "head", (0.25, 0.031, side * 0.255), (0.168, 0.144, 0.099), cream, groups)
        base.add_sphere("Eye", "head", (0.312, 0.041, side * 0.328), (0.094, 0.10, 0.044), eyes, groups)
        base.add_sphere("Eye glint", "head", (0.337, 0.070, side * 0.363), (0.030, 0.033, 0.017), cream, groups)
        base.facet("Carapace seam", "torso",
                   [(-0.91, 0.33), (-0.71, 0.56), (-0.41, 0.55), (-0.34, 0.34), (-0.52, 0.15), (-0.81, 0.15)],
                   side * 0.351, 0.09, jade, groups)
    build_limbs(groups, jade, cream, rubber, 1.0)
    for side in ("near_", "far_"):
        base.facet("Energy blade", side + "blade", [(-0.085, 0.02), (0.09, 0.03), (0.09, 0.72), (0.0, 0.91), (-0.076, 0.66)],
                   0.02, 0.045, core, groups)


def build_limbs(groups, hide, plate, dark, bulk):
    for side in ("near_", "far_"):
        for joint in ("upper", "lower", "thigh", "shin"):
            radius = bulk * (0.18 if joint in ("upper", "shin") else 0.23)
            material = plate if joint in ("lower", "thigh") else hide
            base.shell(joint.capitalize(), side + joint,
                       [(0.0, 0.0, radius * 0.72, radius * 0.76), (0.22, 0.0, radius, radius),
                        (0.73, 0.0, radius * 0.92, radius), (1.02, 0.0, radius * 0.65, radius * 0.66)],
                       material, groups, 14)
        base.add_sphere("Shoulder joint", side + "collar", (0.0, 0.0, 0.0),
                        (0.21 * bulk, 0.18 * bulk, 0.20 * bulk), hide, groups, 16, 10)
        base.add_sphere("Fist", side + "wrist", (0.0, 0.125, 0.0),
                        (0.16 * bulk, 0.22 * bulk, 0.16 * bulk), dark, groups, 14, 9)
        base.add_sphere("Knee hinge", side + "shin", (0, 0, 0), (0.15 * bulk, 0.23, 0.15 * bulk), dark, groups)
        base.shell("Foot", side + "foot",
                   [(-0.115, 0.068, 0.27 * bulk, 0.18 * bulk), (-0.083, 0.068, 0.31 * bulk, 0.21 * bulk), (-0.005, 0.085, 0.28 * bulk, 0.21 * bulk),
                    (0.13, 0.015, 0.18 * bulk, 0.17 * bulk)], plate, groups, 16)

def build_hero(scene, hero):
    groups = base.add_joint_groups(scene, base.pose_frames())
    body_color, trim_color, core_color = {
        "H2": ("#25536f", "#cce9dd", "#8cffeb"),
        "H3": ("#396347", "#aed66b", "#ffad9c"),
        "H4": ("#343946", "#d57946", "#ffe8ab"),
    }[hero]
    body = base.make_material(hero + " body", body_color)
    trim = base.make_material(hero + " armor", trim_color, 0.22, 0.43)
    core = base.make_material("HeroCore_" + hero, core_color, emission=1.35)
    dark = base.make_material(hero + " hinges", "#1b2a38", 0.0, 0.70)
    width = 0.245 if hero == "H2" else 0.37
    head_width = 0.27 if hero == "H2" else 0.35
    base.shell("Shaped body", "torso", [(-0.15, 0, width * 0.7, 0.24), (0.13, 0.03, width, 0.31),
               (0.48, 0.01, width + 0.04, 0.33), (0.71, 0.02, 0.21, 0.19)], body, groups, 16)
    base.add_sphere("Helmet", "head", (0.06, 0.03, 0), (head_width, 0.33, 0.28), body, groups, 20, 14)
    base.facet("Breastplate", "torso", [(-0.18, 0.50), (0.18, 0.55), (0.30, 0.30), (0.09, 0.12), (-0.20, 0.22)],
               0.29, 0.09, trim, groups)
    base.facet("Core light", "torso", [(0.01, 0.41), (0.13, 0.42), (0.20, 0.31), (0.11, 0.21), (0.01, 0.29)],
               0.385, 0.035, core, groups)
    build_limbs(groups, body, trim, dark, 0.77 if hero == "H2" else 0.97)
    for depth, side in ((1, "near_"), (-1, "far_")):
        base.facet("Mask", "head", [(-0.08, 0.12), (0.26, 0.14), (0.34, 0.03), (0.22, -0.09), (-0.06, -0.04)],
                   depth * 0.22, 0.071, dark, groups)
        base.facet("Eye slit", "head", [(0.07, 0.052), (0.29, 0.090), (0.26, 0.014), (0.09, -0.011)],
                   depth * 0.286, 0.021, core, groups)
        base.facet("Energy blade", side + "blade", [(-0.085, 0.02), (0.09, 0.03), (0.09, 0.72), (0.0, 0.91), (-0.076, 0.66)],
                   0.02, 0.045, core, groups)
        if hero == "H2":
            fork = 0.21 if depth > 0 else -0.18
            base.facet("Forked tail", "pelvis", [(0.02, 0.1), (-0.34, 0.14), (-0.91, -0.32 + fork), (-0.39, -0.24)],
                       depth * 0.24, 0.06, trim, groups)
            base.add_sphere("Boot band", side + "foot", (0, 0.08, 0), (0.16, 0.105, 0.15), body, groups)
            base.facet("Wing boot", side + "foot", [(0.12, 0.04), (-0.22, 0.11), (-0.68, 0.42), (-0.36, -0.04)],
                       depth * 0.17, 0.07, trim, groups)
        elif hero == "H4":
            base.add_sphere("Round ear", "head", (-0.14, 0.26, depth * 0.28), (0.14, 0.15, 0.105), trim, groups, 9, 6)
            base.shell("Drum glove", side + "wrist", [(0.01, 0, 0.18, 0.16), (0.08, 0, 0.31, 0.25),
                       (0.25, 0, 0.32, 0.26), (0.29, 0, 0.25, 0.20)], trim, groups, 12)
            base.shell("Drum rim", side + "wrist", [(0.21, 0, 0.32, 0.26), (0.25, 0, 0.34, 0.28),
                       (0.33, 0, 0.33, 0.27), (0.31, 0, 0.26, 0.20)], dark, groups, 22)
            base.add_sphere("DrumFace", side + "wrist", (0, 0.281, 0), (0.27, 0.025, 0.21), core, groups, 22, 8)
            for pip in range(3):
                x = (pip - 1) * 0.14
                base.facet("DrumPip" + str(pip), side + "wrist",
                           [(x - 0.047, 0.12), (x + 0.047, 0.12), (x + 0.047, 0.207), (x - 0.047, 0.207)],
                           0.271, 0.045, core, groups)
    if hero == "H3":
        base.facet("Rolled leaf", "head", [(-0.18, 0.24), (-0.30, 0.53), (-0.51, 0.72), (-0.30, 0.72),
                   (0.02, 0.58), (0.12, 0.36)], 0.015, 0.19, trim, groups)
        base.facet("Leaf vein", "head", [(-0.26, 0.29), (-0.29, 0.53), (-0.46, 0.68), (-0.20, 0.56)],
                   0.088, 0.052, core, groups)
        petal = base.make_material("Petal enamel", "#ff7790", 0.04, 0.42)
        base.facet("Bud stem", "pelvis", [(-0.12, 0.05), (-0.39, 0.21), (-0.43, 0.08), (-0.12, -0.04)], 0.27, 0.05, trim, groups)
        base.add_sphere("Bud bell", "pelvis", (-0.37, -0.03, 0.36), (0.16, 0.20, 0.17), petal, groups, 18, 12)


def build_shrimp(scene):
    groups = base.add_joint_groups(scene, base.pose_frames(0))
    coral = base.make_material("HitHide_Coral", "#b04738")
    peach = base.make_material("HitPlate_Peach", "#f39b6e")
    plum = base.make_material("Dark hinges", "#563040")
    eye = base.make_material("Shrimp light", "#6df8f5", emission=1.6)
    base.add_sphere("Carapace", "torso", (-0.13, 0.31, 0), (0.39, 0.47, 0.34), coral, groups, 8, 6)
    base.facet("Wedge head", "head",
               [(-0.33, 0.16), (-0.09, 0.30), (0.22, 0.27), (0.63, -0.045), (0.15, -0.16), (-0.26, -0.11)],
               0, 0.30, coral, groups)
    for depth in (-0.18, 0.18):
        base.facet("Bent antenna", "head",
                   [(-0.05, 0.15), (-0.40, 0.57), (-1.00, 0.73), (-1.04, 0.77), (-0.38, 0.66), (0.11, 0.19)],
                   depth, 0.037, peach, groups)
        base.add_sphere("Eye", "head", (0.30, 0.04, depth * 1.8), (0.108, 0.078, 0.060), eye, groups, 8, 5)
    for index in range(3):
        depth = (index - 1) * 0.215
        base.facet("FanTail", "pelvis",
                   [(-0.15, 0.09), (-0.63, 0.41), (-0.97 + abs(depth) * 0.5, 0.82),
                    (-0.63, 0.99), (-0.42, 0.77), (-0.31, 0.26)], depth, 0.10, peach, groups)
    for side in ("near_", "far_"):
        for level in (0.2, 0.43, 0.66):
            base.shell("Folded spring", side + "shin", [(level, 0, 0.145, 0.15), (level + 0.1, 0, 0.169, 0.17),
                       (level + 0.15, 0, 0.15, 0.145)], coral, groups, 12)
    build_limbs(groups, coral, peach, plum, 0.79)


def build_whale(scene):
    groups = base.add_joint_groups(scene, base.pose_frames(2))
    indigo = base.make_material("HitHide_Indigo", "#263856")
    slate = base.make_material("HitPlate_Slate", "#477b9c")
    steel = base.make_material("Bellows ribs", "#a29692")
    vent = base.make_material("Dark square vent", "#171f2b")
    eye = base.make_material("Whale light", "#ffcc67", emission=1.6)
    base.add_sphere("Deep hull", "torso", (-0.08, 0.26, 0.0), (0.57, 0.67, 0.63), indigo, groups, 10, 6)
    base.shell("Square snout", "head",
               [(-0.21, 0.29, 0.45, 0.37), (-0.05, 0.29, 0.59, 0.48), (0.31, 0.25, 0.56, 0.45),
                (0.39, 0.19, 0.36, 0.36)], indigo, groups, 8)
    base.shell("WhaleJaw", "head", [(-0.29, 0.35, 0.34, 0.36), (-0.21, 0.39, 0.49, 0.44),
               (-0.13, 0.41, 0.47, 0.47)], slate, groups, 12)
    for index in range(3):
        level = 0.06 + index * 0.165
        base.shell("Bellows rib", "torso", [(level, 0.24, 0.34, 0.47), (level + 0.07, 0.29, 0.34, 0.51),
                                          (level + 0.12, 0.19, 0.34, 0.45)], steel, groups, 8)
    for side in (-1, 1):
        base.facet("Square vent", "head", [(0.57, 0.235), (0.86, 0.20), (0.85, -0.15), (0.58, -0.105)],
                   side * 0.302, 0.087, vent, groups)
        base.facet("Overhanging cheek", "head", [(-0.24, 0.13), (0.16, 0.36), (0.60, 0.25), (0.34, 0.045)],
                   side * 0.355, 0.10, slate, groups)
        base.add_sphere("Eye", "head", (0.31, 0.205, side * 0.452), (0.105, 0.063, 0.042), eye, groups, 8, 5)
        for index in range(2):
            y = 0.33 + index * 0.26
            base.facet("Back plate", "torso", [(-0.74, y), (-0.84, y + 0.27), (-0.32, y + 0.26), (-0.17, y + 0.05)],
                       side * 0.274, 0.24, slate, groups)
    build_limbs(groups, indigo, slate, vent, 1.25)


STAR_GATE_SPECS = [
    ("N03", 0, "#3d6b6d", "#72c4c2", "#f4d27b"),
    ("N04", 2, "#3f4a5a", "#8a9eae", "#7de4ff"),
    ("N05", 1, "#335a73", "#6cc6d0", "#d7f4ff"),
    ("N06", 4, "#493f57", "#bd8d67", "#ffcf6e"),
    ("N07", 3, "#504b66", "#b7a8df", "#f9f1ff"),
    ("N08", 2, "#536069", "#aac9d1", "#dffbff"),
    ("N09", 1, "#60464a", "#d58c6e", "#ffb86b"),
    ("N10", 2, "#594b3d", "#c99754", "#ffdd8a"),
    ("N11", 0, "#434d61", "#8aa4bf", "#c6e8ff"),
    ("N12", 4, "#3b334b", "#a98bbf", "#ff7eaa"),
]


def build_star_gate_monster(scene, name, palette, hide_color, plate_color, glow_color):
    groups = base.add_joint_groups(scene, base.pose_frames(palette))
    hide = base.make_material("HitHide_" + name, hide_color, 0.06, 0.65)
    plate = base.make_material("HitPlate_" + name, plate_color, 0.28, 0.34)
    glow = base.make_material("HitPlateGlow_" + name, glow_color, 0.0, 0.28, 1.5)
    dark = base.make_material("MonsterDark_" + name, "#151b2b", 0.12, 0.55)
    bulk = 1.3 if palette in (2, 4) else 0.87
    build_limbs(groups, hide, plate, dark, bulk)
    base.add_sphere("Body", "torso", (-0.03, 0.23, 0), (0.36 * bulk, 0.44, 0.37 * bulk), hide, groups, 9, 6)
    base.add_sphere("Skull", "head", (0.015, -0.04, 0), (0.35 * bulk, 0.30, 0.28 * bulk), hide, groups, 10, 7)
    eye = base.make_material("Eye_" + name, glow_color, emission=1.35)
    for side in (-1, 1):
        base.add_sphere("Eye", "head", (0.25, 0.036, side * 0.216 * bulk), (0.090, 0.065, 0.049), eye, groups, 8, 5)
    base.facet("Torso panel", "torso", [(-0.32, 0.48), (0.26, 0.48), (0.35, 0.23), (0.09, 0.01), (-0.29, 0.17)],
               0.31 * bulk, 0.065, plate, groups)

    if name == "N03":
        for side in (-1, 1):
            base.facet("Sail ear", "head", [(-0.43, 0.12), (-0.78, 0.88), (-0.10, 0.69), (0.34, 0.23)], side * 0.46, 0.11, plate, groups)
            base.facet("Sail fold", "head", [(-0.39, 0.17), (-0.68, 0.69), (-0.20, 0.55), (0.12, 0.25)], side * 0.50, 0.035, glow, groups)
    elif name == "N04":
        rotor = bpy.data.objects.new("WindmillRotor", None)
        scene.collection.objects.link(rotor)
        rotor.parent = groups["torso"]
        rotor.location = (-0.65, -0.39, 0.46)
        groups["rotor"] = rotor
        base.add_sphere("Windmill hub", "rotor", (0, 0, 0.06), (0.13, 0.13, 0.07), glow, groups, 10, 6)
        for index in range(4):
            turn = index * math.pi / 2
            outline = [(x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn))
                       for x, y in [(0.01, 0.04), (0.04, 0.41), (0.25, 0.54), (0.19, 0.24), (0.08, 0.03)]]
            base.facet("Windmill blade", "rotor", outline, 0.0, 0.065, plate, groups)
        base.add_sphere("Owl mask", "head", (0.18, 0.00, 0.13), (0.23, 0.24, 0.19), plate, groups, 10, 7)
    elif name == "N05":
        for side in (-1, 1):
            base.facet("Antenna horn", "head", [(0.00, 0.31), (-0.18, 0.78), (-0.04, 0.69), (0.18, 0.36)], side * 0.36, 0.09, plate, groups)
            base.facet("Antenna branch", "head", [(-0.08, 0.58), (-0.44, 0.87), (-0.35, 0.64), (-0.03, 0.50)], side * 0.39, 0.055, glow, groups)
    elif name == "N06":
        for index, joint in enumerate(("near_wrist", "far_wrist")):
            pivot = bpy.data.objects.new("BellPivot" + str(index), None)
            scene.collection.objects.link(pivot)
            pivot.parent = groups[joint]
            pivot.location = (0, 0, 0.24)
            groups["bell"] = pivot
            size = 1.22 if index == 0 else 0.72
            profile = [(0.09, -0.12), (0.15, -0.20), (0.27, -0.40), (0.35, -0.46),
                       (0.29, -0.46), (0.22, -0.37), (0.11, -0.19), (0.07, -0.13)]
            vertices = [(-size * height, size * radius * math.cos(i * math.tau / 12),
                         size * radius * math.sin(i * math.tau / 12)) for radius, height in profile for i in range(12)]
            faces = [(r * 12 + i, r * 12 + (i + 1) % 12, (r + 1) % 8 * 12 + (i + 1) % 12,
                      (r + 1) % 8 * 12 + i) for r in range(8) for i in range(12)]
            base.build_mesh("Hollow bell", "bell", vertices, faces, plate, groups)
            base.add_sphere("Clapper", "bell", (0.43 * size, 0, 0), (0.078, 0.078, 0.078), glow, groups, 8, 5)
    elif name == "N07":
        base.facet("Short beak", "head", [(0.22, 0.11), (0.54, 0.045), (0.41, -0.13), (0.24, -0.08)], 0.0, 0.10, plate, groups)
        for side, joint in ((1, "near_lower"), (-1, "far_lower")):
            base.facet("Mirror plate", joint, [(-0.20, 0.14), (0.02, 0.73), (0.24, 0.14), (0.02, -0.18)], side * 0.25, 0.11, plate, groups)
            base.facet("Mirror edge", joint, [(-0.13, 0.17), (0.02, 0.58), (0.16, 0.17), (0.02, -0.09)], side * 0.29, 0.035, glow, groups)
    elif name == "N08":
        base.facet("Snow wedge", "head", [(0.16, 0.25), (0.84, 0.19), (0.94, -0.02), (0.25, -0.15)], 0.0, 0.14, plate, groups)
        for side, joint in ((1, "near_wrist"), (-1, "far_wrist")):
            base.facet("Shovel palm", joint, [(-0.12, 0.08), (0.06, 0.75), (0.36, 0.72), (0.31, 0.02)], side * 0.18, 0.12, plate, groups)
    elif name == "N09":
        base.add_sphere("Throat pouch", "head", (0.28, -0.01, 0.0), (0.25, 0.31, 0.24), glow, groups, 12, 8)
        base.facet("Pouch rim", "head", [(0.08, 0.17), (0.46, 0.20), (0.52, -0.02), (0.05, -0.06)], 0.25, 0.04, plate, groups)
        for side, joint in ((1, "near_foot"), (-1, "far_foot")):
            base.facet("Wide foot", joint, [(-0.16, 0.06), (0.34, 0.10), (0.49, -0.05), (-0.10, -0.16)], side * 0.16, 0.09, plate, groups)
    elif name == "N10":
        base.facet("Rhinoceros horn", "head", [(0.28, 0.28), (0.88, 0.42), (0.75, 0.20), (0.31, 0.08)], 0.0, 0.17, plate, groups)
        for side in (-1, 1):
            base.facet("Square chimney", "torso", [(-0.67, 0.41), (-0.42, 0.41), (-0.42, 0.95), (-0.67, 0.95)], side * 0.34, 0.07, plate, groups)
            base.facet("Chimney glow", "torso", [(-0.62, 0.84), (-0.47, 0.84), (-0.47, 0.93), (-0.62, 0.93)], side * 0.39, 0.025, glow, groups)
    elif name == "N11":
        for side, joint in ((1, "near_lower"), (-1, "far_lower")):
            base.shell("Long forearm", joint, [(-0.08, 0.0, 0.13, 0.13), (0.45, 0.0, 0.18, 0.18), (0.98, 0.0, 0.16, 0.16), (1.42, 0.0, 0.11, 0.12)], hide, groups, 10)
            base.facet("Shadow palm", "torso", [(-0.34, 0.18), (-0.06, 0.50), (0.17, 0.22), (-0.06, -0.04)], side * 0.41, 0.035, plate, groups)
        base.facet("Broken hand plate", "torso", [(-0.66, 0.18), (-0.32, 0.39), (-0.10, 0.18), (-0.32, -0.06)], 0.42, 0.055, glow, groups)
    elif name == "N12":
        base.facet("Tails", "pelvis", [(-0.72, 0.30), (-0.35, 0.10), (-0.05, -0.36), (-0.62, -0.07)], 0.0, 0.14, plate, groups)
        base.facet("Tails far", "pelvis", [(-0.68, 0.28), (-0.41, 0.07), (-0.12, -0.40), (-0.56, -0.11)], -0.02, 0.10, glow, groups)
        for index in range(10):
            segment = [(-0.54 + radius * math.cos(turn), 0.55 + radius * math.sin(turn))
                       for radius, turn in [(0.68, index * math.pi / 6), (0.68, (index + 1) * math.pi / 6),
                                            (0.42, (index + 1) * math.pi / 6), (0.42, index * math.pi / 6)]]
            base.facet("Broken beat disk", "torso", segment, 0.23, 0.05, plate, groups)
        base.add_sphere("Chest cavity", "torso", (0.18, 0.30, 0.47), (0.21, 0.20, 0.036), dark, groups, 10, 6)
        base.add_sphere("Heart light", "torso", (0.17, 0.30, 0.507), (0.106, 0.116, 0.02), glow, groups)
        base.facet("ChestDoor", "torso", [(0.0, 0.45), (0.32, 0.43), (0.37, 0.26), (0.15, 0.14), (0.0, 0.21)],
                   0.55, 0.044, plate, groups)


def main():
    base.MODEL_DIR = str(Path(base.MODEL_DIR) / "star_gate")
    Path(base.MODEL_DIR).mkdir(exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for filename, build in (("H1", build_turtle), ("N01", build_shrimp), ("N02", build_whale)):
        base.export_scene(base.new_model_scene(filename, build), filename + ".glb")
    for name in ("H2", "H3", "H4"):
        base.export_scene(base.new_model_scene(name, lambda scene, hero=name: build_hero(scene, hero)), name + ".glb")
    for name, palette, hide_color, plate_color, glow_color in STAR_GATE_SPECS:
        scene = base.new_model_scene(
            name,
            lambda active_scene, model_name=name, model_palette=palette, model_hide=hide_color,
            model_plate=plate_color, model_glow=glow_color: build_star_gate_monster(
                active_scene, model_name, model_palette, model_hide, model_plate, model_glow
            ),
        )
        base.export_scene(scene, name + ".glb")


if __name__ == "__main__":
    main()
