import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUTPUT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "assets", "models", "towers"))
os.makedirs(OUTPUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, roughness=0.65, metallic=0.0, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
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


def add_bevel(obj, width=0.025, segments=1):
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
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


def add_ico(name, radius, loc, mat, subdiv=1, scale=(1, 1, 1), rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=radius, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    return obj


def add_uv_sphere(name, radius, loc, mat, segs=16, rings=10, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    return obj


def add_torus(name, major_r, minor_r, loc, mat, rot=(0, 0, 0), major_seg=20, minor_seg=8):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=major_seg,
        minor_segments=minor_seg,
        major_radius=major_r,
        minor_radius=minor_r,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.active_object
    obj.name = name
    assign_mat(obj, mat)
    return obj


def add_banner(prefix, x, y, z, h, w, pole_mat, cloth_mat, trim_mat, rot_z=0.0):
    add_cyl(f"{prefix}_Pole", 0.035, h, (x, y, z + h * 0.5), pole_mat, vertices=6, bevel=0.0)
    add_cone(f"{prefix}_Tip", 0.07, 0.005, 0.18, (x, y, z + h + 0.09), trim_mat, vertices=6, bevel=0.0)
    dx = math.cos(rot_z) * (w * 0.5 + 0.03)
    dy = math.sin(rot_z) * (w * 0.5 + 0.03)
    add_box(f"{prefix}_Cloth", (w, 0.04, h * 0.42), (x + dx, y + dy, z + h * 0.72), cloth_mat, rot=(0, 0, rot_z), bevel=0.005)
    add_box(f"{prefix}_Trim", (w * 0.85, 0.05, 0.09), (x + dx, y + dy, z + h * 0.72), trim_mat, rot=(0, 0, rot_z), bevel=0.005)


def add_battlements(prefix, radius, z_base, count, size_xyz, mat):
    for i in range(count):
        ang = (2.0 * math.pi * i) / count
        px = math.cos(ang) * radius
        py = math.sin(ang) * radius
        add_box(f"{prefix}_{i}", size_xyz, (px, py, z_base + size_xyz[2] * 0.5), mat, rot=(0, 0, ang), bevel=0.015)


def add_square_crenellations(prefix, half_w, z_base, size_w, size_h, mat):
    offsets = [-half_w, 0.0, half_w]
    idx = 0
    for sx in (-half_w, half_w):
        for sy in offsets:
            add_box(f"{prefix}_{idx}", (size_w, size_w, size_h), (sx, sy, z_base + size_h * 0.5), mat, bevel=0.015)
            idx += 1
    for sy in (-half_w, half_w):
        add_box(f"{prefix}_{idx}", (size_w, size_w, size_h), (0.0, sy, z_base + size_h * 0.5), mat, bevel=0.015)
        idx += 1


def palette():
    return {
        "stone_light": make_mat("StoneLight", (0.58, 0.56, 0.51), roughness=0.82),
        "stone_mid": make_mat("StoneMid", (0.42, 0.41, 0.39), roughness=0.85),
        "stone_dark": make_mat("StoneDark", (0.24, 0.24, 0.26), roughness=0.85),
        "obsidian": make_mat("Obsidian", (0.14, 0.12, 0.14), roughness=0.65, metallic=0.15),
        "marble": make_mat("Marble", (0.83, 0.81, 0.77), roughness=0.45),
        "wood_dark": make_mat("WoodDark", (0.25, 0.15, 0.08), roughness=0.78),
        "wood_warm": make_mat("WoodWarm", (0.44, 0.27, 0.13), roughness=0.74),
        "blue_roof": make_mat("WarcraftBlue", (0.09, 0.28, 0.62), roughness=0.48),
        "blue_deep": make_mat("WarcraftBlueDeep", (0.06, 0.18, 0.44), roughness=0.52),
        "emerald": make_mat("ElvenEmerald", (0.08, 0.44, 0.24), roughness=0.46),
        "crimson": make_mat("CrimsonRed", (0.58, 0.10, 0.09), roughness=0.50),
        "violet": make_mat("KirinViolet", (0.34, 0.14, 0.56), roughness=0.45),
        "gold": make_mat("GoldTrim", (0.88, 0.68, 0.20), roughness=0.28, metallic=0.85),
        "bronze": make_mat("Bronze", (0.66, 0.44, 0.20), roughness=0.35, metallic=0.82),
        "iron": make_mat("Iron", (0.22, 0.24, 0.28), roughness=0.42, metallic=0.85),
        "amber_glow": make_mat("AmberGlow", (1.0, 0.68, 0.10), roughness=0.2, emission=(1.0, 0.58, 0.06), emission_strength=2.2),
        "fire_glow": make_mat("FireGlow", (1.0, 0.30, 0.02), roughness=0.2, emission=(1.0, 0.28, 0.02), emission_strength=2.6),
        "arcane_glow": make_mat("ArcaneGlow", (0.28, 0.58, 1.0), roughness=0.15, emission=(0.24, 0.55, 1.0), emission_strength=2.4),
        "frost_glow": make_mat("FrostGlow", (0.28, 0.86, 1.0), roughness=0.12, emission=(0.22, 0.82, 1.0), emission_strength=2.2),
        "frost_ice": make_mat("FrostIce", (0.16, 0.60, 0.84), roughness=0.18, emission=(0.14, 0.52, 0.80), emission_strength=0.9),
        "storm_glow": make_mat("StormGlow", (0.22, 0.80, 1.0), roughness=0.1, emission=(0.22, 0.78, 1.0), emission_strength=2.6),
        "emerald_glow": make_mat("EmeraldGlow", (0.18, 0.92, 0.42), roughness=0.2, emission=(0.14, 0.85, 0.35), emission_strength=2.1),
    }


def normalize_and_export(filename):
    bpy.ops.object.select_all(action="DESELECT")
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


# 1. Tier 1: Scout Tower (Spähturm) ~3.8m tall
def build_scout_tower():
    clear_scene()
    p = palette()
    add_cyl("Plinth", 1.15, 0.45, (0, 0, 0.225), p["stone_mid"], vertices=8)
    add_cyl("PlinthCap", 1.02, 0.14, (0, 0, 0.50), p["stone_light"], vertices=8)
    # Four sturdy angled timber legs
    for sx in (-0.60, 0.60):
        for sy in (-0.60, 0.60):
            add_box(f"Leg_{sx}_{sy}", (0.18, 0.18, 1.85), (sx, sy, 1.42), p["wood_dark"], bevel=0.015)
    # Cross timber braces
    for rot_z in (0, math.pi * 0.5):
        add_box(f"BraceA_{rot_z}", (1.15, 0.10, 0.10), (0, 0, 1.25), p["wood_warm"], rot=(0, 0, rot_z), bevel=0.01)
    # Watchdeck platform
    add_box("DeckBase", (1.85, 1.85, 0.20), (0, 0, 2.38), p["wood_warm"])
    # Parapet railing
    for sx in (-0.82, 0.82):
        add_box(f"RailX_{sx}", (0.14, 1.80, 0.34), (sx, 0, 2.64), p["wood_dark"])
    for sy in (-0.82, 0.82):
        add_box(f"RailY_{sy}", (1.80, 0.14, 0.34), (0, sy, 2.64), p["wood_dark"])
    # Roof support posts
    for sx in (-0.72, 0.72):
        for sy in (-0.72, 0.72):
            add_box(f"Post_{sx}_{sy}", (0.13, 0.13, 0.82), (sx, sy, 2.86), p["wood_dark"])
    # Royal blue pyramidal Warcraft roof + gold finial
    add_cone("Roof", 1.15, 0.08, 1.12, (0, 0, 3.68), p["blue_roof"], vertices=4, rot=(0, 0, math.pi * 0.25), bevel=0.02)
    add_cyl("FinialBase", 0.16, 0.15, (0, 0, 4.20), p["gold"], vertices=8)
    add_cone("Finial", 0.11, 0.01, 0.34, (0, 0, 4.40), p["gold"], vertices=8)
    add_banner("ScoutFlag", 0.88, 0.88, 2.48, 1.35, 0.48, p["wood_dark"], p["blue_roof"], p["gold"], rot_z=0.4)
    normalize_and_export("scout_tower.glb")


# 2. Tier 2A: Guard Tower (Wachturm) ~5.0m tall
def build_guard_tower():
    clear_scene()
    p = palette()
    add_box("BasePlinth", (2.25, 2.25, 0.50), (0, 0, 0.25), p["stone_dark"])
    # Corner stone buttresses
    for sx in (-0.95, 0.95):
        for sy in (-0.95, 0.95):
            add_box(f"Buttress_{sx}_{sy}", (0.45, 0.45, 1.40), (sx, sy, 0.95), p["stone_mid"])
    add_box("MainShaft", (1.76, 1.76, 2.70), (0, 0, 1.85), p["stone_light"])
    add_box("BeltTrim", (1.92, 1.92, 0.18), (0, 0, 2.05), p["stone_dark"])
    # Arrow slits
    for ang in (0, math.pi * 0.5, math.pi, math.pi * 1.5):
        px = math.cos(ang) * 0.89
        py = math.sin(ang) * 0.89
        add_box(f"Slit_{ang}", (0.06, 0.18, 0.55), (px, py, 2.55), p["obsidian"], rot=(0, 0, ang), bevel=0.0)
    # Corbelled stone overhang & battlements
    add_box("Overhang", (2.12, 2.12, 0.30), (0, 0, 3.25), p["stone_mid"])
    add_square_crenellations("Crenel", 0.92, 3.40, 0.30, 0.40, p["stone_light"])
    # Roof posts & steep Warcraft blue roof
    for sx in (-0.68, 0.68):
        for sy in (-0.68, 0.68):
            add_box(f"Post_{sx}_{sy}", (0.15, 0.15, 0.85), (sx, sy, 3.80), p["wood_dark"])
    add_cone("Roof", 1.24, 0.10, 1.42, (0, 0, 4.76), p["blue_roof"], vertices=4, rot=(0, 0, math.pi * 0.25))
    add_cone("RoofTrim", 1.28, 1.14, 0.14, (0, 0, 4.10), p["gold"], vertices=4, rot=(0, 0, math.pi * 0.25))
    add_cone("Finial", 0.14, 0.01, 0.40, (0, 0, 5.56), p["gold"], vertices=8)
    # Mounted ballista silhouette on front parapet
    add_box("BallistaArm", (0.95, 0.12, 0.12), (0.85, 0, 3.55), p["wood_warm"])
    add_box("BallistaStock", (0.75, 0.16, 0.14), (0.85, 0, 3.55), p["iron"], rot=(0, 0, math.pi * 0.5))
    add_banner("GuardFlag", -0.96, 0.96, 3.40, 1.55, 0.55, p["iron"], p["blue_roof"], p["gold"], rot_z=-0.5)
    normalize_and_export("guard_tower.glb")


# 3. Tier 3A-1: Marksman Spire (Scharfschützen-Bastion) ~6.6m tall
def build_marksman_spire():
    clear_scene()
    p = palette()
    add_cyl("BaseOct", 1.25, 0.55, (0, 0, 0.275), p["stone_dark"], vertices=8)
    add_cyl("MidShaft", 0.92, 2.80, (0, 0, 1.90), p["stone_light"], vertices=8)
    # 4 Golden-capped flying buttresses
    for i in range(4):
        ang = i * math.pi * 0.5 + math.pi * 0.25
        px = math.cos(ang) * 0.98
        py = math.sin(ang) * 0.98
        add_box(f"Buttress_{i}", (0.38, 0.28, 1.95), (px, py, 1.25), p["stone_mid"], rot=(0, 0, ang))
        add_cone(f"ButCap_{i}", 0.22, 0.02, 0.42, (px * 1.05, py * 1.05, 2.40), p["gold"], vertices=6)
    # Elevated sniper crow's nest
    add_cyl("NestRim", 1.18, 0.28, (0, 0, 3.42), p["stone_dark"], vertices=8)
    add_cyl("NestGold", 1.22, 0.10, (0, 0, 3.56), p["gold"], vertices=8)
    add_battlements("NestCrenel", 1.04, 3.60, 8, (0.26, 0.34, 0.42), p["stone_light"])
    # Slender upper spire column + tall gothic blue/gold cone
    add_cyl("UpperShaft", 0.68, 1.10, (0, 0, 4.10), p["marble"], vertices=8)
    add_cone("TallSpire", 0.96, 0.06, 2.25, (0, 0, 5.72), p["blue_roof"], vertices=8)
    add_torus("SpireRing1", 0.72, 0.06, (0, 0, 4.90), p["gold"], major_seg=12)
    add_torus("SpireRing2", 0.46, 0.05, (0, 0, 5.65), p["gold"], major_seg=12)
    # Glowing amber sniper sighting crystal at apex
    add_ico("Turret_Crystal", 0.24, (0, 0, 6.95), p["amber_glow"], subdiv=1, scale=(0.8, 0.8, 1.4))
    add_banner("MarksmanBanner", 0.95, 0.0, 3.60, 1.65, 0.58, p["gold"], p["blue_deep"], p["gold"], rot_z=0.0)
    normalize_and_export("marksman_spire.glb")


# 4. Tier 3A-2: Ranger Keep (Waldläufer-Zitadelle) ~6.1m tall
def build_ranger_keep():
    clear_scene()
    p = palette()
    add_cyl("BaseStone", 1.22, 0.48, (0, 0, 0.24), p["marble"], vertices=8)
    add_cyl("TrunkShaft", 0.88, 2.25, (0, 0, 1.55), p["wood_warm"], vertices=8)
    # 4 Graceful leaf-curved pillars
    for i in range(4):
        ang = i * math.pi * 0.5
        px = math.cos(ang) * 0.94
        py = math.sin(ang) * 0.94
        add_box(f"ElvenPillar_{i}", (0.24, 0.24, 2.85), (px, py, 1.70), p["marble"], rot=(0, 0, ang))
    # Lower emerald pagoda eave
    add_cone("LowerEave", 1.38, 0.70, 0.62, (0, 0, 2.95), p["emerald"], vertices=8)
    add_torus("LowerGold", 1.34, 0.05, (0, 0, 2.66), p["gold"], major_seg=16)
    # Twin side archery balconies
    for sx in (-1.15, 1.15):
        add_box(f"Balcony_{sx}", (0.58, 0.95, 0.24), (sx, 0, 3.22), p["wood_dark"])
        add_box(f"BalRail_{sx}", (0.10, 0.92, 0.36), (sx * 1.18, 0, 3.50), p["gold"])
    # Upper sanctuary & sweeping emerald crown roof
    add_cyl("UpperBody", 0.72, 1.15, (0, 0, 3.82), p["marble"], vertices=8)
    add_cone("UpperRoof", 1.38, 0.08, 1.55, (0, 0, 5.12), p["emerald"], vertices=8)
    add_torus("UpperGold", 1.34, 0.05, (0, 0, 4.38), p["gold"], major_seg=16)
    add_ico("Turret_WindGem", 0.24, (0, 0, 6.08), p["emerald_glow"], subdiv=1, scale=(0.85, 0.85, 1.45))
    add_banner("RangerBanner", 0.0, 1.02, 3.30, 1.55, 0.56, p["gold"], p["emerald"], p["gold"], rot_z=1.57)
    normalize_and_export("ranger_keep.glb")


# 5. Tier 2B: Cannon Tower (Kanonenturm) ~4.6m tall
def build_cannon_tower():
    clear_scene()
    p = palette()
    add_cyl("DrumBase", 1.30, 0.55, (0, 0, 0.275), p["stone_dark"], vertices=12)
    add_cyl("DrumBody", 1.16, 2.15, (0, 0, 1.62), p["stone_mid"], vertices=12)
    # Iron reinforcement bands
    add_torus("IronBand1", 1.18, 0.06, (0, 0, 1.05), p["iron"], major_seg=16)
    add_torus("IronBand2", 1.18, 0.06, (0, 0, 2.15), p["iron"], major_seg=16)
    # Wide bastion platform
    add_cyl("BastionDeck", 1.34, 0.36, (0, 0, 2.86), p["stone_light"], vertices=12)
    add_battlements("CannonCrenel", 1.18, 3.04, 8, (0.30, 0.42, 0.38), p["stone_dark"])
    # Heavy bronze mortar cannon on top
    add_box("Carriage", (0.95, 0.72, 0.34), (0, 0, 3.22), p["wood_dark"])
    add_cyl("Barrel", 0.30, 1.35, (0.22, 0, 3.68), p["bronze"], vertices=12, rot=(0, math.radians(62), 0))
    add_torus("MuzzleRing", 0.32, 0.06, (0.78, 0, 3.98), p["gold"], rot=(0, math.radians(62), 0), major_seg=12)
    # Stacked cannonballs & powder barrel
    add_cyl("PowderBarrel", 0.20, 0.44, (-0.72, 0.48, 3.26), p["wood_warm"], vertices=10)
    for bx, by, bz in [(-0.72, -0.45, 3.16), (-0.54, -0.45, 3.16), (-0.63, -0.60, 3.16), (-0.63, -0.50, 3.31)]:
        add_uv_sphere(f"Shot_{bx}_{bz}", 0.11, (bx, by, bz), p["iron"], segs=10, rings=8)
    add_banner("CannonFlag", -0.92, -0.72, 3.04, 1.45, 0.50, p["iron"], p["crimson"], p["gold"], rot_z=-0.8)
    normalize_and_export("cannon_tower.glb")


# 6. Tier 3B-1: Siege Bombard (Belagerungs-Mörser) ~5.8m tall
def build_siege_bombard():
    clear_scene()
    p = palette()
    add_cyl("FortBase", 1.38, 0.60, (0, 0, 0.30), p["stone_dark"], vertices=8)
    add_cyl("ArmorBody", 1.24, 2.35, (0, 0, 1.75), p["iron"], vertices=8)
    # Heavy dwarven stone pillars & gold forge vents
    for i in range(4):
        ang = i * math.pi * 0.5 + math.pi * 0.25
        px = math.cos(ang) * 1.15
        py = math.sin(ang) * 1.15
        add_box(f"ArmorPlate_{i}", (0.42, 0.52, 2.40), (px, py, 1.65), p["stone_mid"], rot=(0, 0, ang))
        add_box(f"Vent_{i}", (0.12, 0.32, 0.55), (px * 1.12, py * 1.12, 1.65), p["fire_glow"], rot=(0, 0, ang), bevel=0.0)
    # Massive bastion crown & gear collar
    add_cyl("GearCollar", 1.42, 0.26, (0, 0, 3.05), p["bronze"], vertices=12)
    add_cyl("Deck", 1.32, 0.30, (0, 0, 3.30), p["stone_dark"], vertices=8)
    # Twin colossal bombard barrels!
    add_box("TwinMount", (1.10, 1.05, 0.55), (-0.10, 0, 3.72), p["iron"])
    for sy in (-0.34, 0.34):
        add_cyl(f"Bombard_{sy}", 0.28, 1.65, (0.28, sy, 4.18), p["iron"], vertices=12, rot=(0, math.radians(58), 0))
        add_torus(f"BreechGold_{sy}", 0.30, 0.06, (-0.18, sy, 3.88), p["gold"], rot=(0, math.radians(58), 0), major_seg=12)
        add_torus(f"MuzzleGold_{sy}", 0.31, 0.06, (0.95, sy, 4.58), p["gold"], rot=(0, math.radians(58), 0), major_seg=12)
        add_uv_sphere(f"MuzzleGlow_{sy}", 0.16, (0.98, sy, 4.60), p["fire_glow"], segs=10, rings=8)
    # Tall dwarven armored turret hood / anvil crest
    add_cone("AnvilCrest", 0.55, 0.22, 0.85, (-0.42, 0, 4.45), p["bronze"], vertices=6)
    add_banner("SiegeFlag", -0.88, 0.88, 3.45, 1.65, 0.56, p["iron"], p["crimson"], p["gold"], rot_z=0.4)
    normalize_and_export("siege_bombard.glb")


# 7. Tier 3B-2: Dragonfire Bastion (Drachenfeuer-Turm) ~6.2m tall
def build_dragonfire_bastion():
    clear_scene()
    p = palette()
    add_cyl("ObsidianBase", 1.32, 0.55, (0, 0, 0.275), p["obsidian"], vertices=8)
    add_cyl("FurnaceShaft", 1.08, 2.55, (0, 0, 1.80), p["obsidian"], vertices=8)
    # Glowing magma core visible through furnace ribs
    add_cyl("MagmaCore", 0.86, 1.95, (0, 0, 1.85), p["fire_glow"], vertices=8, bevel=0.0)
    for i in range(6):
        ang = (2.0 * math.pi * i) / 6.0
        px = math.cos(ang) * 0.96
        py = math.sin(ang) * 0.96
        add_box(f"Rib_{i}", (0.28, 0.28, 2.65), (px, py, 1.80), p["bronze"], rot=(0, 0, ang))
    # Brass collar + fiery cauldron rim
    add_cyl("CauldronBase", 1.30, 0.42, (0, 0, 3.25), p["bronze"], vertices=8)
    add_torus("BrassRing", 1.32, 0.08, (0, 0, 3.48), p["gold"], major_seg=16)
    # 4 Dragon-horn curved prongs around roaring brazier
    for i in range(4):
        ang = i * math.pi * 0.5 + math.pi * 0.25
        px = math.cos(ang) * 1.05
        py = math.sin(ang) * 1.05
        add_cone(f"Horn_{i}", 0.26, 0.04, 1.85, (px, py, 4.30), p["obsidian"], vertices=6, rot=(math.sin(ang) * -0.25, math.cos(ang) * 0.25, ang))
        add_cone(f"HornTip_{i}", 0.12, 0.02, 0.45, (px * 0.82, py * 0.82, 5.25), p["gold"], vertices=6)
    # Roaring Dragonfire Flame Core (named Flame_ so Godot can pulse it!)
    add_ico("Flame_Outer", 0.62, (0, 0, 4.10), p["fire_glow"], subdiv=2, scale=(0.9, 0.9, 1.55))
    add_ico("Flame_Core", 0.38, (0, 0, 4.45), p["amber_glow"], subdiv=1, scale=(0.8, 0.8, 1.65))
    normalize_and_export("dragonfire_bastion.glb")


# 8. Tier 2C: Arcane Tower (Arkaner Turm) ~5.2m tall
def build_arcane_tower():
    clear_scene()
    p = palette()
    add_cyl("IvoryBase", 1.18, 0.50, (0, 0, 0.25), p["stone_mid"], vertices=10)
    add_cyl("IvoryShaft", 0.86, 2.75, (0, 0, 1.85), p["marble"], vertices=10)
    # Kirin Tor violet & gold decorative bands
    add_torus("ArcBand1", 0.92, 0.06, (0, 0, 1.25), p["gold"], major_seg=16)
    add_torus("ArcBand2", 0.92, 0.06, (0, 0, 2.45), p["gold"], major_seg=16)
    for i in range(4):
        ang = i * math.pi * 0.5
        px = math.cos(ang) * 0.84
        py = math.sin(ang) * 0.84
        add_box(f"Window_{i}", (0.10, 0.26, 0.72), (px, py, 1.85), p["violet"], rot=(0, 0, ang))
    # Flared Dalaran crown
    add_cone("CrownFlare", 0.88, 1.18, 0.55, (0, 0, 3.45), p["violet"], vertices=10)
    add_torus("CrownGold", 1.18, 0.07, (0, 0, 3.72), p["gold"], major_seg=16)
    # 4 Open cradle pillars holding the floating arcane crystal
    for i in range(4):
        ang = i * math.pi * 0.5 + math.pi * 0.25
        px = math.cos(ang) * 0.82
        py = math.sin(ang) * 0.82
        add_cone(f"Pillar_{i}", 0.16, 0.04, 1.15, (px, py, 4.25), p["marble"], vertices=6)
    # Floating Arcane Crystal + Tilted Golden Rune Ring
    add_ico("Crystal_Arcane", 0.42, (0, 0, 4.60), p["arcane_glow"], subdiv=1, scale=(0.75, 0.75, 1.45))
    add_torus("Ring_Arcane", 0.76, 0.045, (0, 0, 4.60), p["gold"], rot=(math.radians(24), math.radians(15), 0), major_seg=20)
    normalize_and_export("arcane_tower.glb")


# 9. Tier 3C-1: Frost Obelisk (Frost-Obelisk) ~6.3m tall
def build_frost_obelisk():
    clear_scene()
    p = palette()
    add_cyl("GlacialBase", 1.28, 0.52, (0, 0, 0.26), p["stone_dark"], vertices=8)
    add_cyl("PalePlinth", 1.06, 0.45, (0, 0, 0.74), p["marble"], vertices=8)
    # Base bursting ice spikes
    for i in range(6):
        ang = (2.0 * math.pi * i) / 6.0
        px = math.cos(ang) * 0.96
        py = math.sin(ang) * 0.96
        add_cone(f"BaseIce_{i}", 0.26, 0.02, 1.45, (px, py, 1.15), p["frost_ice"], vertices=5, rot=(math.sin(ang) * 0.28, math.cos(ang) * -0.28, ang))
    # Tall tapered runic obelisk monolith
    add_cone("ObeliskShaft", 0.78, 0.42, 3.20, (0, 0, 2.55), p["marble"], vertices=4, rot=(0, 0, math.pi * 0.25))
    add_torus("FrostCollar", 0.72, 0.06, (0, 0, 3.10), p["frost_ice"], major_seg=12)
    # Radiant cyan Frost Core Crystal at apex
    add_ico("Crystal_FrostCore", 0.48, (0, 0, 5.15), p["frost_glow"], subdiv=1, scale=(0.72, 0.72, 1.80))
    # 4 Orbiting floating ice shards
    for i in range(4):
        ang = i * math.pi * 0.5
        px = math.cos(ang) * 0.92
        py = math.sin(ang) * 0.92
        add_ico(f"Ring_IceShard_{i}", 0.22, (px, py, 4.75), p["frost_glow"], subdiv=1, scale=(0.5, 0.5, 1.8), rot=(math.sin(ang) * 0.25, math.cos(ang) * -0.25, ang))
    normalize_and_export("frost_obelisk.glb")


# 10. Tier 3C-2: Storm Conduit (Sturm-Zitadelle) ~6.5m tall
def build_storm_conduit():
    clear_scene()
    p = palette()
    add_cyl("StormBase", 1.26, 0.52, (0, 0, 0.26), p["stone_dark"], vertices=10)
    add_cyl("MarblePylon", 0.90, 2.55, (0, 0, 1.75), p["marble"], vertices=10)
    # Decorative bronze-and-blue ribs
    for i in range(4):
        ang = i * math.pi * 0.5
        px = math.cos(ang) * 0.92
        py = math.sin(ang) * 0.92
        add_box(f"ConduitRib_{i}", (0.22, 0.22, 2.75), (px, py, 1.85), p["bronze"], rot=(0, 0, ang))
    add_cyl("CrownCap", 1.08, 0.36, (0, 0, 3.18), p["blue_deep"], vertices=10)
    # Triple ascending copper-gold Tesla conductor rings
    add_torus("TeslaRing1", 0.96, 0.065, (0, 0, 3.65), p["gold"], major_seg=20)
    add_torus("TeslaRing2", 0.78, 0.055, (0, 0, 4.25), p["bronze"], major_seg=20)
    add_torus("TeslaRing3", 0.60, 0.045, (0, 0, 4.82), p["gold"], major_seg=20)
    # 3 Curved lightning prongs arching around the storm orb
    for i in range(3):
        ang = (2.0 * math.pi * i) / 3.0
        px = math.cos(ang) * 0.85
        py = math.sin(ang) * 0.85
        add_cone(f"Prong_{i}", 0.14, 0.02, 2.35, (px, py, 4.65), p["bronze"], vertices=6, rot=(math.sin(ang) * -0.18, math.cos(ang) * 0.18, ang))
    # Brilliant Storm Orb + Halo Ring
    add_uv_sphere("Orb_StormCore", 0.44, (0, 0, 5.55), p["storm_glow"], segs=14, rings=10)
    add_torus("Ring_StormHalo", 0.72, 0.04, (0, 0, 5.55), p["gold"], rot=(math.radians(32), math.radians(-22), 0), major_seg=20)
    normalize_and_export("storm_conduit.glb")


# 11. Tier 3A-3: Skyguard Flak (Greifen-Flak-Turm) ~6.1m tall
def build_skyguard_flak():
    clear_scene()
    p = palette()
    add_cyl("SkyBase", 1.24, 0.50, (0, 0, 0.25), p["stone_dark"], vertices=8)
    add_cyl("SkyShaft", 0.88, 2.70, (0, 0, 1.85), p["marble"], vertices=8)
    # Golden griffin wing fins on left & right
    for sx in (-1.05, 1.05):
        add_box(f"WingCrest_{sx}", (0.58, 0.14, 1.25), (sx, 0, 2.55), p["gold"], rot=(0, sx * -0.25, 0))
    add_cyl("SkyDeck", 1.22, 0.34, (0, 0, 3.35), p["blue_roof"], vertices=8)
    add_battlements("SkyCrenel", 1.06, 3.52, 8, (0.24, 0.30, 0.34), p["marble"])
    # Twin skyward-angled Alliance AA ballistas
    add_box("SkyMount", (0.95, 0.90, 0.42), (0, 0, 3.75), p["gold"])
    for sy in (-0.30, 0.30):
        add_cyl(f"SkyBarrel_{sy}", 0.14, 1.45, (0.18, sy, 4.35), p["blue_deep"], vertices=8, rot=(0, math.radians(32), 0))
        add_box(f"SkyBow_{sy}", (0.10, 0.72, 0.10), (0.45, sy, 4.65), p["gold"])
    add_ico("Turret_SkyLens", 0.28, (0, 0, 5.15), p["frost_glow"], subdiv=1, scale=(0.8, 0.8, 1.3))
    add_banner("SkyBanner", -0.88, 0.0, 3.55, 1.55, 0.52, p["gold"], p["blue_roof"], p["gold"], rot_z=0.0)
    normalize_and_export("skyguard_flak.glb")


# 12. Tier 3B-3: Flak Battery (Zwergen-Flak-Bastion) ~5.5m tall
def build_flak_battery():
    clear_scene()
    p = palette()
    add_cyl("FlakBase", 1.34, 0.55, (0, 0, 0.275), p["stone_dark"], vertices=8)
    add_cyl("FlakBody", 1.16, 2.15, (0, 0, 1.60), p["iron"], vertices=8)
    add_torus("FlakBand", 1.20, 0.08, (0, 0, 2.25), p["bronze"], major_seg=16)
    add_cyl("FlakDeck", 1.36, 0.36, (0, 0, 2.86), p["stone_mid"], vertices=12)
    add_battlements("FlakCrenel", 1.18, 3.04, 8, (0.28, 0.38, 0.36), p["iron"])
    # Armored octagonal AA turret + quad skyward flak barrels
    add_cyl("Turret_FlakHead", 0.78, 0.62, (0, 0, 3.45), p["bronze"], vertices=8)
    for sx in (-0.28, 0.28):
        for sy in (-0.24, 0.24):
            add_cyl(f"FlakGun_{sx}_{sy}", 0.12, 1.55, (sx + 0.15, sy, 4.35), p["iron"], vertices=8, rot=(0, math.radians(24), 0))
            add_torus(f"FlakTip_{sx}_{sy}", 0.14, 0.035, (sx + 0.45, sy, 5.02), p["gold"], rot=(0, math.radians(24), 0), major_seg=10)
    add_banner("FlakBanner", -0.95, -0.70, 3.04, 1.55, 0.52, p["iron"], p["crimson"], p["gold"], rot_z=-0.5)
    normalize_and_export("flak_battery.glb")


# 13. Tier 3C-3: Banisher Spire (Kirin-Tor-Runenturm) ~6.5m tall
def build_banisher_spire():
    clear_scene()
    p = palette()
    add_cyl("BanBase", 1.24, 0.52, (0, 0, 0.26), p["obsidian"], vertices=8)
    add_cyl("BanShaft", 0.86, 2.85, (0, 0, 1.92), p["violet"], vertices=8)
    for i in range(4):
        ang = i * math.pi * 0.5
        px = math.cos(ang) * 0.86
        py = math.sin(ang) * 0.86
        add_box(f"BanPillar_{i}", (0.22, 0.22, 3.10), (px, py, 2.00), p["obsidian"], rot=(0, 0, ang))
    add_torus("BanGold1", 0.96, 0.06, (0, 0, 1.45), p["gold"], major_seg=16)
    add_torus("BanGold2", 0.96, 0.06, (0, 0, 2.85), p["gold"], major_seg=16)
    add_cone("BanCrown", 1.12, 0.62, 0.65, (0, 0, 3.65), p["obsidian"], vertices=8)
    # Floating magenta/amethyst eye crystal + twin crossing rune rings
    magenta = make_mat("BanishMagenta", (0.92, 0.26, 1.0), roughness=0.15, emission=(0.88, 0.22, 1.0), emission_strength=2.5)
    add_ico("Crystal_Banish", 0.44, (0, 0, 5.10), magenta, subdiv=1, scale=(0.75, 0.75, 1.6))
    add_torus("Ring_Rune1", 0.84, 0.045, (0, 0, 5.10), p["gold"], rot=(math.radians(32), math.radians(20), 0), major_seg=20)
    add_torus("Ring_Rune2", 0.74, 0.04, (0, 0, 5.10), magenta, rot=(math.radians(-32), math.radians(25), 0), major_seg=20)
    normalize_and_export("banisher_spire.glb")


# 14. Tier 2D: Sanctum Shrine (Schrein des Lichts) ~5.0m tall
def build_sanctum_shrine():
    clear_scene()
    p = palette()
    add_cyl("SancBase", 1.24, 0.48, (0, 0, 0.24), p["marble"], vertices=8)
    add_cyl("SancStep", 1.04, 0.35, (0, 0, 0.65), p["gold"], vertices=8)
    # 4 Golden paladin pillars supporting a glowing solar arch
    for i in range(4):
        ang = i * math.pi * 0.5 + math.pi * 0.25
        px = math.cos(ang) * 0.78
        py = math.sin(ang) * 0.78
        add_box(f"SancPillar_{i}", (0.26, 0.26, 2.45), (px, py, 2.00), p["marble"], rot=(0, 0, ang))
        add_cone(f"SancCap_{i}", 0.20, 0.04, 0.42, (px, py, 3.42), p["gold"], vertices=6)
    add_torus("SancHalo", 0.88, 0.07, (0, 0, 3.30), p["gold"], major_seg=16)
    add_cone("SancDome", 0.92, 0.12, 0.85, (0, 0, 3.85), p["blue_roof"], vertices=8)
    add_ico("Crystal_Light", 0.44, (0, 0, 2.35), p["amber_glow"], subdiv=1, scale=(0.82, 0.82, 1.45))
    normalize_and_export("sanctum_shrine.glb")


# 15. Tier 3D-1: Gold Vault Tower (Schatz-Obelisk) ~6.0m tall
def build_gold_vault_tower():
    clear_scene()
    p = palette()
    add_cyl("VaultBase", 1.30, 0.52, (0, 0, 0.26), p["marble"], vertices=8)
    add_cyl("VaultBody", 0.98, 2.40, (0, 0, 1.70), p["marble"], vertices=8)
    # Golden treasury chests around the base
    for i in range(4):
        ang = i * math.pi * 0.5
        px = math.cos(ang) * 1.02
        py = math.sin(ang) * 1.02
        add_box(f"Chest_{i}", (0.42, 0.56, 0.38), (px, py, 0.70), p["wood_warm"], rot=(0, 0, ang))
        add_box(f"ChestGold_{i}", (0.45, 0.59, 0.12), (px, py, 0.82), p["gold"], rot=(0, 0, ang))
    add_torus("VaultCollar", 1.08, 0.08, (0, 0, 2.95), p["gold"], major_seg=16)
    add_cone("VaultCrown", 1.12, 0.55, 0.85, (0, 0, 3.45), p["gold"], vertices=8)
    # Radiant spinning Giant Gold Coin/Emblem at apex
    add_cyl("Orb_GoldCoin", 0.62, 0.20, (0, 0, 4.95), p["amber_glow"], vertices=16, rot=(math.radians(90), 0, 0))
    add_torus("Ring_CoinRim", 0.76, 0.06, (0, 0, 4.95), p["gold"], rot=(math.radians(22), math.radians(-18), 0), major_seg=20)
    normalize_and_export("gold_vault_tower.glb")


# 16. Tier 3D-2: War Banner Spire (Kommando-Bastion) ~6.4m tall
def build_war_banner_spire():
    clear_scene()
    p = palette()
    add_cyl("CmdBase", 1.28, 0.52, (0, 0, 0.26), p["stone_dark"], vertices=8)
    add_cyl("CmdBody", 0.94, 2.80, (0, 0, 1.90), p["stone_light"], vertices=8)
    add_cyl("CmdGoldBelt", 1.04, 0.22, (0, 0, 2.25), p["gold"], vertices=8)
    add_cyl("CmdDeck", 1.24, 0.34, (0, 0, 3.42), p["blue_deep"], vertices=8)
    add_cone("CmdRoof", 1.12, 0.14, 1.35, (0, 0, 4.25), p["blue_roof"], vertices=8)
    add_ico("Flame_Beacon", 0.42, (0, 0, 5.45), p["amber_glow"], subdiv=1, scale=(0.85, 0.85, 1.45))
    add_torus("Ring_Cmd", 0.74, 0.05, (0, 0, 5.45), p["gold"], rot=(math.radians(28), 0, 0), major_seg=16)
    # 4 Tall Alliance war banners around platform
    for i in range(4):
        ang = i * math.pi * 0.5 + math.pi * 0.25
        px = math.cos(ang) * 1.02
        py = math.sin(ang) * 1.02
        add_banner(f"CmdFlag_{i}", px, py, 3.45, 1.75, 0.52, p["gold"], p["blue_roof"], p["gold"], rot_z=ang)
    normalize_and_export("war_banner_spire.glb")


if __name__ == "__main__":
    build_scout_tower()
    build_guard_tower()
    build_marksman_spire()
    build_ranger_keep()
    build_cannon_tower()
    build_siege_bombard()
    build_dragonfire_bastion()
    build_arcane_tower()
    build_frost_obelisk()
    build_storm_conduit()
    build_skyguard_flak()
    build_flak_battery()
    build_banisher_spire()
    build_sanctum_shrine()
    build_gold_vault_tower()
    build_war_banner_spire()
    print("ALL 16 TOWERS GENERATED SUCCESSFULLY!")
