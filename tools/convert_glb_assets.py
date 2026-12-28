import glob
import os
import sys

import bpy


source_dir = sys.argv[sys.argv.index("--source") + 1]
output_dir = sys.argv[sys.argv.index("--output") + 1]
os.makedirs(output_dir, exist_ok=True)

for source_path in glob.glob(os.path.join(source_dir, "*.glb")):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

    bpy.ops.import_scene.gltf(filepath=source_path)

    base_name = os.path.basename(source_path)
    output_path = os.path.join(output_dir, base_name)
    bpy.ops.export_scene.gltf(
        filepath=output_path,
        export_format="GLB",
        export_yup=True,
        export_cameras=False,
        export_lights=False,
        export_animations=True,
    )

    print("CONVERTED:", base_name)
