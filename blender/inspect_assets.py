import json
import os
import bpy
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ASSETS_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "assets", "models"))
OUT_JSON = os.path.join(SCRIPT_DIR, "asset_metrics.json")


def inspect_glb(filepath):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=filepath)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    armatures = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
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
    actions = [a.name for a in bpy.data.actions]
    return {
        "min_xyz": [round(min_v.x, 3), round(min_v.y, 3), round(min_v.z, 3)],
        "max_xyz": [round(max_v.x, 3), round(max_v.y, 3), round(max_v.z, 3)],
        "size_xyz": [
            round(max_v.x - min_v.x, 3),
            round(max_v.y - min_v.y, 3),
            round(max_v.z - min_v.z, 3),
        ],
        "has_armature": len(armatures) > 0,
        "actions": actions,
    }


def main():
    report = {}
    for sub in ("towers", "env", "enemies"):
        folder = os.path.join(ASSETS_ROOT, sub)
        report[sub] = {}
        for fn in sorted(os.listdir(folder)):
            if fn.endswith(".glb"):
                report[sub][fn] = inspect_glb(os.path.join(folder, fn))
    with open(OUT_JSON, "w") as f:
        json.dump(report, f, indent=2)
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
