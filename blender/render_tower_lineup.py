import math
import os
import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TOWERS_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "assets", "models", "towers"))
OUT_PNG = os.path.join(SCRIPT_DIR, "blender_tower_lineup.png")

TOWER_ORDER = [
    "scout_tower.glb",
    "guard_tower.glb",
    "marksman_spire.glb",
    "ranger_keep.glb",
    "cannon_tower.glb",
    "siege_bombard.glb",
    "dragonfire_bastion.glb",
    "arcane_tower.glb",
    "frost_obelisk.glb",
    "storm_conduit.glb",
]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    # Sunlit meadow ground strip
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
    ground = bpy.context.active_object
    mat_g = bpy.data.materials.new("Meadow")
    mat_g.use_nodes = True
    bsdf = next(n for n in mat_g.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.16, 0.34, 0.12, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.85
    ground.data.materials.append(mat_g)

    # Import all 10 towers in 2 neat rows of 5
    for idx, fn in enumerate(TOWER_ORDER):
        path = os.path.join(TOWERS_DIR, fn)
        before = set(bpy.context.scene.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        imported = [o for o in bpy.context.scene.objects if o not in before]
        row = idx // 5
        col = idx % 5
        tx = (col - 2) * 4.5
        ty = (0.5 - row) * 5.2
        for o in imported:
            if o.parent is None:
                o.location.x += tx
                o.location.y += ty

    # Warm sun light
    bpy.ops.object.light_add(type="SUN", location=(10, -10, 18))
    sun = bpy.context.active_object
    sun.data.energy = 3.2
    sun.data.color = (1.0, 0.94, 0.84)
    sun.rotation_euler = (math.radians(42), math.radians(15), math.radians(-30))

    # World sky
    world = bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.38, 0.56, 0.82, 1.0)
    bg.inputs["Strength"].default_value = 0.9

    # Camera
    bpy.ops.object.camera_add(location=(0.0, -19.5, 11.5), rotation=(math.radians(60), 0, 0))
    cam = bpy.context.active_object
    cam.data.lens = 34
    scene.camera = cam

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1440
    scene.render.resolution_y = 810
    scene.render.filepath = OUT_PNG
    bpy.ops.render.render(write_still=True)
    print("Rendered lineup to", OUT_PNG)


if __name__ == "__main__":
    main()
