import math
import os
import bpy
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUTPUT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "assets", "models", "enemies"))
os.makedirs(OUTPUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, roughness=0.65, metallic=0.0, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_bevel(obj, width=0.02):
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = 1
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(32)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


def add_box(name, size, loc, mat, rot=(0, 0, 0), bevel=0.02):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        add_bevel(obj, width=bevel)
    assign_mat(obj, mat)
    return obj


def add_cyl(name, radius, depth, loc, mat, vertices=10, rot=(0, 0, 0), bevel=0.015):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if bevel > 0:
        add_bevel(obj, width=bevel)
    assign_mat(obj, mat)
    return obj


def add_cone(name, r1, r2, depth, loc, mat, vertices=8, rot=(0, 0, 0), bevel=0.01):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if bevel > 0:
        add_bevel(obj, width=bevel)
    assign_mat(obj, mat)
    return obj


def add_uv_sphere(name, radius, loc, mat, segs=14, rings=10, scale=(1, 1, 1), rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=radius, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    return obj


def normalize_and_export(filename):
    # Forward in Godot (+Z) corresponds to -Y in Blender glTF export
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_v = Vector((1e9, 1e9, 1e9))
    max_v = Vector((-1e9, -1e9, -1e9))
    for obj in meshes:
        ev = obj.evaluated_get(depsgraph)
        for corner in ev.bound_box:
            wc = ev.matrix_world @ Vector(corner)
            min_v.x = min(min_v.x, wc.x)
            min_v.y = min(min_v.y, wc.y)
            min_v.z = min(min_v.z, wc.z)
            max_v.x = max(max_v.x, wc.x)
            max_v.y = max(max_v.y, wc.y)
            max_v.z = max(max_v.z, wc.z)

    cx = (min_v.x + max_v.x) * 0.5
    cy = (min_v.y + max_v.y) * 0.5
    cz = min_v.z
    for obj in meshes:
        obj.location.x -= cx
        obj.location.y -= cy
        obj.location.z -= cz

    out_path = os.path.join(OUTPUT_DIR, filename)
    if hasattr(bpy.ops.export_scene, "gltf"):
        bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", export_materials="EXPORT")
    else:
        bpy.ops.wm.gltf_export(filepath=out_path, export_format="GLB", export_materials="EXPORT")
    print(f"Exported enemy {filename}: size=({max_v.x-min_v.x:.2f}, {max_v.y-min_v.y:.2f}, {max_v.z-min_v.z:.2f})")


# 1. Gargoyle Drake (Flying unit, faces -Y)
def build_gargoyle_drake():
    clear_scene()
    slate = make_mat("GargoyleSlate", (0.28, 0.24, 0.36), roughness=0.65)
    wing_mem = make_mat("GargoyleWing", (0.40, 0.22, 0.44), roughness=0.72)
    horn = make_mat("GargoyleHorn", (0.72, 0.68, 0.60), roughness=0.55)
    eye = make_mat("GargoyleEye", (1.0, 0.72, 0.14), roughness=0.2, emission=(1.0, 0.65, 0.10), emission_strength=2.6)

    # Torso & chest facing -Y
    add_box("Torso", (0.62, 1.05, 0.52), (0, 0, 0.55), slate, rot=(math.radians(15), 0, 0))
    add_box("Head", (0.44, 0.52, 0.40), (0, -0.68, 0.72), slate)
    add_cone("Snout", 0.18, 0.06, 0.32, (0, -0.98, 0.68), slate, vertices=6, rot=(math.radians(90), 0, 0))
    for sx in (-0.16, 0.16):
        add_cone(f"Horn_{sx}", 0.07, 0.01, 0.40, (sx, -0.58, 1.02), horn, vertices=6, rot=(math.radians(-30), sx * -0.5, 0))
        add_uv_sphere(f"Eye_{sx}", 0.055, (sx * 0.8, -0.92, 0.78), eye, segs=8, rings=6)
    # Tail pointing +Y
    add_cone("Tail", 0.18, 0.03, 1.10, (0, 0.85, 0.42), slate, vertices=6, rot=(math.radians(-78), 0, 0))
    # Wide angular bat wings (named WingL / WingR for flap animation!)
    add_box("WingL", (1.35, 0.72, 0.06), (-0.92, 0.05, 0.78), wing_mem, rot=(0, math.radians(-14), math.radians(-12)), bevel=0.005)
    add_box("WingR", (1.35, 0.72, 0.06), (0.92, 0.05, 0.78), wing_mem, rot=(0, math.radians(14), math.radians(12)), bevel=0.005)
    normalize_and_export("gargoyle_drake.glb")


# 2. Goblin Zeppelin (Flying + Mechanical, faces -Y)
def build_goblin_zeppelin():
    clear_scene()
    balloon = make_mat("ZepBalloon", (0.76, 0.22, 0.14), roughness=0.58)
    cream = make_mat("ZepCream", (0.88, 0.82, 0.68), roughness=0.62)
    wood = make_mat("ZepWood", (0.38, 0.24, 0.12), roughness=0.78)
    brass = make_mat("ZepBrass", (0.78, 0.56, 0.22), roughness=0.35, metallic=0.8)
    iron = make_mat("ZepIron", (0.22, 0.24, 0.28), roughness=0.45, metallic=0.82)

    # Big dirigible balloon along Y
    add_uv_sphere("GasBag", 0.92, (0, 0, 1.85), balloon, segs=16, rings=12, scale=(1.0, 1.65, 0.95))
    add_cone("NoseCone", 0.45, 0.05, 0.55, (0, -1.58, 1.85), iron, vertices=10, rot=(math.radians(90), 0, 0))
    # Decorative cream stripes / ribs
    for y in (-0.65, 0.0, 0.65):
        add_cyl(f"Rib_{y}", 0.94, 0.16, (0, y, 1.85), cream, vertices=16, rot=(math.radians(90), 0, 0), bevel=0.0)
    # Tail fins
    add_box("FinTop", (0.06, 0.65, 0.55), (0, 1.25, 2.55), wood)
    add_box("FinSide", (1.35, 0.55, 0.06), (0, 1.25, 1.85), wood)
    # Hanging timber gondola underneath
    add_box("Gondola", (0.74, 1.20, 0.48), (0, -0.05, 0.58), wood)
    add_box("GondolaTrim", (0.80, 1.26, 0.12), (0, -0.05, 0.80), brass)
    for sx in (-0.30, 0.30):
        for sy in (-0.45, 0.40):
            add_cyl(f"Strut_{sx}_{sy}", 0.04, 0.68, (sx, sy, 1.05), iron, vertices=6, bevel=0.0)
    # Rear brass propeller (named Propeller for spin!)
    add_box("Propeller", (0.95, 0.08, 0.18), (0, 0.68, 0.58), brass, bevel=0.005)
    normalize_and_export("goblin_zeppelin.glb")


# 3. Dwarven Steam Tank (Heavy Mechanical, faces -Y)
def build_steam_tank():
    clear_scene()
    steel = make_mat("TankSteel", (0.34, 0.37, 0.42), roughness=0.45, metallic=0.82)
    dark_iron = make_mat("TankTrack", (0.14, 0.15, 0.17), roughness=0.72, metallic=0.55)
    bronze = make_mat("TankBronze", (0.72, 0.48, 0.20), roughness=0.35, metallic=0.84)
    furnace = make_mat("TankFurnace", (1.0, 0.36, 0.04), roughness=0.2, emission=(1.0, 0.32, 0.02), emission_strength=2.5)

    # Heavy left & right armored treads
    for sx in (-0.72, 0.72):
        add_box(f"Track_{sx}", (0.38, 1.88, 0.48), (sx, 0, 0.24), dark_iron)
    # Sloped main hull
    add_box("Hull", (1.16, 1.68, 0.62), (0, 0, 0.48), steel)
    add_box("Ram", (1.28, 0.34, 0.36), (0, -0.96, 0.28), bronze)
    # Armored turret + forward cannon pointing -Y
    add_box("Turret", (0.86, 0.92, 0.44), (0, 0.08, 0.96), steel)
    add_cyl("Cannon", 0.15, 1.15, (0, -0.82, 0.98), bronze, vertices=10, rot=(math.radians(90), 0, 0))
    # Rear glowing boiler furnace & tall smokestack
    add_box("FurnaceGlow", (0.52, 0.14, 0.32), (0, 0.85, 0.50), furnace, bevel=0.0)
    add_cyl("Smokestack", 0.14, 0.72, (0.30, 0.56, 1.25), dark_iron, vertices=8)
    add_cyl("StackRim", 0.18, 0.10, (0.30, 0.56, 1.60), bronze, vertices=8)
    normalize_and_export("steam_tank.glb")


# 4. Goblin Shredder Mech (Fast Mechanical walker, faces -Y)
def build_shredder_mech():
    clear_scene()
    orange = make_mat("ShredderOrange", (0.84, 0.34, 0.10), roughness=0.52, metallic=0.35)
    iron = make_mat("ShredderIron", (0.24, 0.26, 0.30), roughness=0.42, metallic=0.85)
    glass = make_mat("ShredderGlass", (0.32, 0.88, 0.62), roughness=0.18, emission=(0.24, 0.82, 0.48), emission_strength=1.8)
    blade = make_mat("SawSteel", (0.78, 0.82, 0.88), roughness=0.25, metallic=0.92)

    # Sturdy mech legs
    for sx in (-0.42, 0.42):
        add_box(f"Foot_{sx}", (0.34, 0.52, 0.16), (sx, -0.04, 0.08), iron)
        add_box(f"Leg_{sx}", (0.24, 0.28, 0.65), (sx, 0.06, 0.45), iron)
    # Chunky boiler torso + glass cockpit
    add_box("Chassis", (0.98, 0.86, 0.84), (0, 0.04, 1.12), orange)
    add_uv_sphere("Cockpit", 0.34, (0, -0.30, 1.24), glass, segs=12, rings=8)
    add_cyl("Exhaust", 0.11, 0.58, (-0.30, 0.34, 1.68), iron, vertices=8)
    # Oversized circular saw-blade arm (named SawBlade for spin!)
    add_box("SawArm", (0.22, 0.72, 0.22), (0.66, -0.32, 1.05), iron)
    add_cyl("SawBlade", 0.48, 0.07, (0.72, -0.74, 1.05), blade, vertices=14, rot=(0, math.radians(90), 0), bevel=0.0)
    # Claw arm on left
    add_box("ClawArm", (0.20, 0.64, 0.20), (-0.64, -0.26, 1.05), iron)
    normalize_and_export("shredder_mech.glb")


# 5. Orc Healer Shaman (Support Healer, faces -Y)
def build_healer_shaman():
    clear_scene()
    skin = make_mat("OrcSkin", (0.24, 0.52, 0.22), roughness=0.72)
    robe = make_mat("ShamanRobe", (0.30, 0.18, 0.12), roughness=0.82)
    fur = make_mat("WolfFur", (0.48, 0.44, 0.40), roughness=0.88)
    bone = make_mat("StaffBone", (0.86, 0.82, 0.70), roughness=0.65)
    heal_orb = make_mat("HealGreen", (0.24, 1.0, 0.45), roughness=0.15, emission=(0.18, 0.96, 0.38), emission_strength=2.6)

    # Robe & body
    add_cone("Robe", 0.54, 0.34, 1.05, (0, 0, 0.525), robe, vertices=10)
    add_box("Shoulders", (0.88, 0.46, 0.36), (0, 0, 1.10), fur)
    add_uv_sphere("Head", 0.26, (0, -0.06, 1.44), skin, segs=12, rings=8)
    add_cone("WolfHood", 0.34, 0.08, 0.44, (0, 0.04, 1.66), fur, vertices=8, rot=(math.radians(24), 0, 0))
    # Arms + tall healing totem staff
    add_box("ArmL", (0.22, 0.46, 0.22), (-0.46, -0.18, 1.02), skin)
    add_box("ArmR", (0.22, 0.46, 0.22), (0.46, -0.22, 1.02), skin)
    add_cyl("Staff", 0.06, 1.85, (0.54, -0.44, 0.94), bone, vertices=8)
    add_uv_sphere("HealOrb", 0.22, (0.54, -0.44, 1.98), heal_orb, segs=12, rings=8)
    normalize_and_export("healer_shaman.glb")


# 6. Frost Wyrm Boss (Flying Boss, faces -Y)
def build_frost_wyrm():
    clear_scene()
    bone = make_mat("WyrmBone", (0.56, 0.64, 0.74), roughness=0.62)
    ice = make_mat("WyrmIce", (0.14, 0.56, 0.88), roughness=0.25, emission=(0.12, 0.48, 0.82), emission_strength=0.7)
    core = make_mat("WyrmCore", (0.28, 0.82, 1.0), roughness=0.15, emission=(0.24, 0.76, 1.0), emission_strength=1.8)

    # Ribbed skeletal dragon body along Y
    add_box("Spine", (0.72, 2.20, 0.68), (0, 0.10, 0.95), bone)
    for y in (-0.45, 0.05, 0.55):
        add_box(f"Rib_{y}", (1.10, 0.18, 0.78), (0, y, 0.95), bone)
    add_uv_sphere("FrostHeart", 0.40, (0, -0.15, 0.95), core, segs=12, rings=8)
    # Long horned frost dragon skull facing -Y
    add_box("Neck", (0.42, 0.85, 0.42), (0, -1.25, 1.25), bone, rot=(math.radians(24), 0, 0))
    add_box("Skull", (0.64, 0.88, 0.48), (0, -1.85, 1.48), bone)
    add_cone("Jaw", 0.28, 0.08, 0.65, (0, -2.42, 1.44), bone, vertices=6, rot=(math.radians(90), 0, 0))
    for sx in (-0.28, 0.28):
        add_cone(f"Horn_{sx}", 0.12, 0.02, 0.78, (sx, -1.45, 1.85), ice, vertices=6, rot=(math.radians(-38), sx * -0.4, 0))
        add_uv_sphere(f"Eye_{sx}", 0.08, (sx * 0.8, -2.18, 1.56), core, segs=8, rings=6)
    # Long skeletal tail (+Y)
    add_cone("Tail", 0.28, 0.04, 1.95, (0, 1.85, 0.82), bone, vertices=6, rot=(math.radians(-82), 0, 0))
    # Huge jagged ice wings (WingL / WingR)
    add_box("WingL", (2.15, 1.15, 0.08), (-1.48, 0.10, 1.25), ice, rot=(0, math.radians(-16), math.radians(-12)), bevel=0.01)
    add_box("WingR", (2.15, 1.15, 0.08), (1.48, 0.10, 1.25), ice, rot=(0, math.radians(16), math.radians(12)), bevel=0.01)
    normalize_and_export("frost_wyrm.glb")


if __name__ == "__main__":
    build_gargoyle_drake()
    build_goblin_zeppelin()
    build_steam_tank()
    build_shredder_mech()
    build_healer_shaman()
    build_frost_wyrm()
    print("ALL 6 NEW ENEMY CLASS MODELS GENERATED!")
