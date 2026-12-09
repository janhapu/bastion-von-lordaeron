import math
import os
import bpy
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUTPUT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "assets", "models", "env"))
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


def add_bevel(obj, width=0.025):
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = 1
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(32)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


def add_box(name, size, loc, mat, rot=(0, 0, 0), bevel=0.025):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        add_bevel(obj, width=bevel)
    assign_mat(obj, mat)
    return obj


def add_cyl(name, radius, depth, loc, mat, vertices=8, rot=(0, 0, 0), bevel=0.02):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if bevel > 0:
        add_bevel(obj, width=bevel)
    assign_mat(obj, mat)
    return obj


def add_cone(name, r1, r2, depth, loc, mat, vertices=8, rot=(0, 0, 0), bevel=0.015):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if bevel > 0:
        add_bevel(obj, width=bevel)
    assign_mat(obj, mat)
    return obj


def normalize_and_export(filename):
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
    print(f"Exported {filename}: size=({max_v.x-min_v.x:.2f}, {max_v.y-min_v.y:.2f}, {max_v.z-min_v.z:.2f})")


# 1. Iconic Warcraft Dark Portal (~6.5m tall, facing +X)
def build_dark_portal():
    clear_scene()
    obsidian = make_mat("PortalObsidian", (0.13, 0.12, 0.15), roughness=0.78)
    stone_trim = make_mat("PortalTrim", (0.25, 0.24, 0.27), roughness=0.72)
    iron = make_mat("PortalIron", (0.18, 0.20, 0.24), roughness=0.45, metallic=0.8)
    fel_green = make_mat("FelPortal", (0.08, 0.82, 0.22), roughness=0.15, emission=(0.06, 0.78, 0.18), emission_strength=1.9)
    fel_rune = make_mat("FelRune", (0.18, 0.92, 0.28), roughness=0.2, emission=(0.14, 0.88, 0.24), emission_strength=1.6)

    # Stepped obsidian dais
    add_box("Dais1", (2.8, 6.2, 0.35), (0, 0, 0.175), obsidian)
    add_box("Dais2", (2.2, 5.4, 0.30), (0, 0, 0.50), stone_trim)
    # Twin massive rune pillars along Y (-2.1 and +2.1)
    for sy in (-2.05, 2.05):
        add_box(f"Pillar_{sy}", (1.35, 1.15, 4.65), (0, sy, 2.95), obsidian)
        add_box(f"Cap_{sy}", (1.55, 1.35, 0.42), (0, sy, 5.35), stone_trim)
        add_cone(f"Spike_{sy}", 0.26, 0.02, 1.15, (0, sy, 6.05), iron, vertices=6)
        add_box(f"RuneStrip_{sy}", (1.42, 0.22, 3.6), (0, sy * 0.72, 2.85), fel_rune, bevel=0.0)
    # Arch lintel + horned keystone
    add_box("Lintel", (1.48, 5.45, 0.92), (0, 0, 5.52), stone_trim)
    add_box("Keystone", (1.65, 1.25, 1.20), (0, 0, 5.85), obsidian)
    add_cone("ArchHornL", 0.24, 0.02, 1.25, (0, -0.85, 6.55), iron, vertices=6, rot=(0.3, 0, 0))
    add_cone("ArchHornR", 0.24, 0.02, 1.25, (0, 0.85, 6.55), iron, vertices=6, rot=(-0.3, 0, 0))
    # Glowing fel-green swirling portal surface inside arch
    add_box("PortalEnergy", (0.14, 3.05, 4.45), (0, 0, 2.88), fel_green, bevel=0.0)
    normalize_and_export("dark_portal.glb")


# 2. Medieval Roadside Lantern Post (~2.7m tall)
def build_lantern_post():
    clear_scene()
    wood = make_mat("LanternWood", (0.24, 0.14, 0.08), roughness=0.80)
    iron = make_mat("LanternIron", (0.18, 0.20, 0.22), roughness=0.45, metallic=0.8)
    glass = make_mat("LanternGlow", (1.0, 0.76, 0.30), roughness=0.2, emission=(1.0, 0.70, 0.22), emission_strength=4.5)

    add_cyl("PostBase", 0.16, 0.32, (0, 0, 0.16), iron, vertices=6)
    add_cyl("PostShaft", 0.08, 2.25, (0, 0, 1.38), wood, vertices=6)
    add_box("Arm", (0.55, 0.09, 0.09), (0.22, 0, 2.42), iron)
    add_cyl("LanternCap", 0.18, 0.12, (0.44, 0, 2.30), iron, vertices=6)
    add_box("LanternGlass", (0.20, 0.20, 0.28), (0.44, 0, 2.10), glass, bevel=0.01)
    add_cyl("LanternBottom", 0.15, 0.08, (0.44, 0, 1.93), iron, vertices=6)
    normalize_and_export("lantern_post.glb")


# 3. Alliance War Banner (~3.8m tall)
def build_alliance_banner():
    clear_scene()
    wood = make_mat("PoleWood", (0.30, 0.18, 0.10), roughness=0.78)
    gold = make_mat("PoleGold", (0.90, 0.70, 0.22), roughness=0.28, metallic=0.85)
    blue = make_mat("AllianceBlue", (0.08, 0.28, 0.65), roughness=0.52)

    add_cyl("Plinth", 0.22, 0.22, (0, 0, 0.11), gold, vertices=8)
    add_cyl("Staff", 0.05, 3.45, (0, 0, 1.82), wood, vertices=8)
    add_cone("SpearTip", 0.11, 0.01, 0.35, (0, 0, 3.70), gold, vertices=6)
    add_box("Crossbar", (0.06, 0.92, 0.06), (0, 0, 3.22), gold)
    add_box("BannerCloth", (0.04, 0.76, 1.75), (0.04, 0, 2.32), blue, bevel=0.005)
    add_box("BannerGoldStripe", (0.05, 0.22, 1.55), (0.04, 0, 2.35), gold, bevel=0.005)
    normalize_and_export("alliance_banner.glb")


# 4. Carved Stone Tower Build Pad (~2.5m x 2.5m x 0.10m)
def build_pad():
    clear_scene()
    stone = make_mat("PadStone", (0.46, 0.45, 0.42), roughness=0.82)
    trim = make_mat("PadTrim", (0.30, 0.30, 0.32), roughness=0.85)
    add_box("PadOuter", (2.46, 2.46, 0.08), (0, 0, 0.04), trim, bevel=0.02)
    add_box("PadInner", (2.14, 2.14, 0.10), (0, 0, 0.05), stone, bevel=0.02)
    normalize_and_export("build_pad.glb")


if __name__ == "__main__":
    build_dark_portal()
    build_lantern_post()
    build_alliance_banner()
    build_pad()
    print("ALL MAP PROPS GENERATED SUCCESSFULLY!")
