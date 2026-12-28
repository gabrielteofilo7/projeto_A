import bpy
import sys


for arg in sys.argv:
    if arg.lower().endswith(".glb"):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=arg)
        print("ASSET:", arg)
        print("ACTIONS:", [action.name for action in bpy.data.actions])
        print("NLA_TRACKS:", len(bpy.data.scenes[0].view_layers))
