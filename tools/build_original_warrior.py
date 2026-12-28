import math
import os

import bpy
from mathutils import Vector


ROOT_DIR = r"D:\A_projeto\Game_A\projeto_A"
TEXTURE_DIR = os.path.join(ROOT_DIR, "assets", "textures", "character_armor")
OUTPUT_PATH = os.path.join(ROOT_DIR, "assets", "models_converted", "new-dark-warrior.glb")


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for collection in (bpy.data.meshes, bpy.data.curves, bpy.data.armatures,
                       bpy.data.cameras, bpy.data.lights, bpy.data.materials,
                       bpy.data.actions):
        for data_block in list(collection):
            bpy.data.batch_remove([data_block])


def create_material(name, base_color, metallic=0.0, roughness=0.8,
                    emission=None, emission_energy=0.0):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    principled = material.node_tree.nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = (*base_color, 1.0)
    principled.inputs["Metallic"].default_value = metallic
    principled.inputs["Roughness"].default_value = roughness
    if emission is not None:
        principled.inputs["Emission Color"].default_value = (*emission, 1.0)
        principled.inputs["Emission Strength"].default_value = emission_energy
    return material


def create_armor_material():
    material = bpy.data.materials.new("DarkArmorPBR")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    principled = nodes.get("Principled BSDF")
    principled.inputs["Metallic"].default_value = 0.72
    principled.inputs["Roughness"].default_value = 0.72

    texcoord = nodes.new("ShaderNodeTexCoord")
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (3.0, 3.0, 3.0)
    links.new(texcoord.outputs["UV"], mapping.inputs["Vector"])

    for kind, file_name, color_space in [
        ("diff", "metal_plate_02-diff.jpg", "sRGB"),
        ("nor", "metal_plate_02-nor_gl.jpg", "Non-Color"),
        ("rough", "metal_plate_02-rough.jpg", "Non-Color"),
        ("disp", "metal_plate_02-disp.jpg", "Non-Color"),
    ]:
        image = bpy.data.images.load(os.path.join(TEXTURE_DIR, file_name), check_existing=False)
        image.colorspace_settings.name = color_space
        tex = nodes.new("ShaderNodeTexImage")
        tex.name = kind
        tex.image = image
        tex.interpolation = "Linear"
        links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
        if kind == "diff":
            links.new(tex.outputs["Color"], principled.inputs["Base Color"])
        elif kind == "nor":
            normal = nodes.new("ShaderNodeNormalMap")
            normal.inputs["Strength"].default_value = 0.85
            links.new(tex.outputs["Color"], normal.inputs["Color"])
            links.new(normal.outputs["Normal"], principled.inputs["Normal"])
        elif kind == "rough":
            links.new(tex.outputs["Color"], principled.inputs["Roughness"])
        else:
            output = nodes.get("Material Output")
            links.new(tex.outputs["Color"], output.inputs["Displacement"])
    return material


def parent_to_root(obj, root):
    obj.parent = root
    obj.matrix_parent_inverse = root.matrix_world.inverted()


def finish_mesh(obj, material, root, smooth=True, bevel=0.08):
    if material is not None:
        obj.data.materials.append(material)
    if smooth:
        for polygon in obj.data.polygons:
            polygon.use_smooth = True
    if bevel > 0.0:
        modifier = obj.modifiers.new("EdgeSoftening", "BEVEL")
        modifier.width = bevel
        modifier.segments = 2
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    parent_to_root(obj, root)


def create_cube(name, location, scale, material, root, rotation=(0.0, 0.0, 0.0),
                bevel=0.08):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location, rotation=rotation)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    finish_mesh(obj, material, root, smooth=False, bevel=bevel)
    return obj


def create_sphere(name, location, scale, material, root, bevel=0.04):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=24,
        ring_count=12,
        radius=1.0,
        location=location,
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    finish_mesh(obj, material, root, smooth=True, bevel=bevel)
    return obj


def create_cylinder(name, location, radius, depth, material, root,
                    rotation=(0.0, 0.0, 0.0), bevel=0.04):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=20,
        radius=radius,
        depth=depth,
        location=location,
        rotation=rotation,
    )
    obj = bpy.context.object
    obj.name = name
    finish_mesh(obj, material, root, smooth=True, bevel=bevel)
    return obj


def create_cone(name, location, radius1, radius2, depth, material, root,
                rotation=(0.0, 0.0, 0.0), bevel=0.03):
    bpy.ops.mesh.primitive_cone_add(
        vertices=18,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
        location=location,
        rotation=rotation,
    )
    obj = bpy.context.object
    obj.name = name
    finish_mesh(obj, material, root, smooth=True, bevel=bevel)
    return obj


def create_torus(name, location, major_radius, minor_radius, material, root,
                 rotation=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=32,
        minor_segments=8,
        location=location,
        rotation=rotation,
        major_radius=major_radius,
        minor_radius=minor_radius,
    )
    obj = bpy.context.object
    obj.name = name
    finish_mesh(obj, material, root, smooth=True, bevel=0.0)
    return obj


def create_blade(name, location, material, root):
    vertices = [
        (-0.10, -0.08, 0.0),
        (0.10, -0.08, 0.0),
        (0.18, 1.20, 0.0),
        (-0.18, 1.20, 0.0),
        (-0.10, -0.08, 0.08),
        (0.10, -0.08, 0.08),
        (0.18, 1.20, 0.08),
        (-0.18, 1.20, 0.08),
    ]
    faces = [
        (0, 1, 2, 3),
        (4, 7, 6, 5),
        (0, 4, 5, 1),
        (1, 5, 6, 2),
        (2, 6, 7, 3),
        (3, 7, 4, 0),
    ]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    finish_mesh(obj, material, root, smooth=False, bevel=0.025)
    return obj


def make_warrior():
    bpy.ops.object.empty_add(type="PLAIN_AXES", location=(0.0, 0.0, 0.0))
    root = bpy.context.object
    root.name = "NewDarkWarrior"

    armor = create_armor_material()
    cloth = create_material("ShadowCloth", (0.018, 0.018, 0.025), metallic=0.0,
                            roughness=0.92)
    leather = create_material("DarkLeather", (0.055, 0.032, 0.022), metallic=0.05,
                              roughness=0.82)
    gold = create_material("AntiqueGold", (0.45, 0.22, 0.055), metallic=0.88,
                           roughness=0.34)
    blade = create_material("EnergyBlade", (0.35, 0.10, 0.025), metallic=0.52,
                            roughness=0.25, emission=(1.0, 0.24, 0.035),
                            emission_energy=2.2)
    eye = create_material("CyanEyes", (0.05, 0.38, 0.55), metallic=0.15,
                          roughness=0.18, emission=(0.05, 0.85, 1.0),
                          emission_energy=4.0)

    create_cube("Torso", (0.0, 1.34, 0.0), (0.58, 0.62, 0.36), armor, root,
                bevel=0.12)
    create_cube("Pelvis", (0.0, 0.76, 0.0), (0.48, 0.34, 0.30), cloth, root,
                bevel=0.10)
    create_cube("ChestPlate", (0.0, 1.48, -0.34), (0.50, 0.48, 0.12), armor,
                root, bevel=0.09)
    create_cube("WaistGuard", (0.0, 0.89, -0.28), (0.46, 0.18, 0.10), gold,
                root, bevel=0.06)
    create_torus("ChestCrest", (0.0, 1.40, -0.47), 0.24, 0.055, gold, root,
                 rotation=(math.radians(90.0), 0.0, 0.0))

    create_sphere("Head", (0.0, 2.08, 0.0), (0.29, 0.35, 0.31), cloth, root)
    create_sphere("Helmet", (0.0, 2.20, 0.0), (0.43, 0.40, 0.40), armor,
                  root)
    create_cube("FacePlate", (0.0, 2.06, -0.31), (0.28, 0.22, 0.10), armor,
                root, bevel=0.08)
    create_cube("Eye_L", (-0.11, 2.09, -0.405), (0.055, 0.022, 0.022), eye,
                root, bevel=0.018)
    create_cube("Eye_R", (0.11, 2.09, -0.405), (0.055, 0.022, 0.022), eye,
                root, bevel=0.018)

    for side, sign in [("L", -1.0), ("R", 1.0)]:
        create_sphere("Shoulder_%s" % side, (sign * 0.70, 1.58, 0.0),
                      (0.34, 0.30, 0.34), armor, root)
        for spike_index in range(3):
            create_cone(
                "ShoulderSpike_%s_%d" % (side, spike_index),
                (sign * (0.72 + spike_index * 0.10), 1.76 + spike_index * 0.08,
                 -0.02),
                0.10,
                0.02,
                0.48,
                armor,
                root,
                rotation=(0.0, 0.0, math.radians(sign * 28.0)),
            )
        create_cylinder("Arm_%s" % side, (sign * 0.62, 1.26, 0.0),
                        0.16, 0.70, armor, root,
                        rotation=(0.0, 0.0, math.radians(sign * 8.0)))
        create_cylinder("Forearm_%s" % side, (sign * 0.68, 0.86, -0.02),
                        0.14, 0.72, armor, root,
                        rotation=(0.0, 0.0, math.radians(sign * 5.0)))
        create_sphere("Hand_%s" % side, (sign * 0.71, 0.48, -0.02),
                      (0.16, 0.17, 0.16), leather, root)

        create_cylinder("Thigh_%s" % side, (sign * 0.27, 0.38, 0.0),
                        0.19, 0.72, armor, root)
        create_cylinder("Shin_%s" % side, (sign * 0.27, -0.24, 0.0),
                        0.16, 0.70, armor, root)
        create_cube("Boot_%s" % side, (sign * 0.27, -0.70, -0.12),
                    (0.22, 0.28, 0.42), armor, root, bevel=0.08)

    create_cone("Horn_L", (-0.30, 2.53, 0.0), 0.16, 0.025, 0.72, armor,
                root, rotation=(0.0, 0.0, math.radians(28.0)))
    create_cone("Horn_R", (0.30, 2.53, 0.0), 0.16, 0.025, 0.72, armor,
                root, rotation=(0.0, 0.0, math.radians(-28.0)))
    create_cone("HornRear_L", (-0.36, 2.42, 0.22), 0.13, 0.02, 0.58, armor,
                root, rotation=(math.radians(20.0), 0.0, math.radians(42.0)))
    create_cone("HornRear_R", (0.36, 2.42, 0.22), 0.13, 0.02, 0.58, armor,
                root, rotation=(math.radians(20.0), 0.0, math.radians(-42.0)))

    bpy.ops.object.empty_add(type="PLAIN_AXES", location=(0.76, 0.48, -0.04))
    weapon = bpy.context.object
    weapon.name = "weapon"
    weapon.parent = root
    weapon.matrix_parent_inverse = root.matrix_world.inverted()
    create_blade("WeaponBlade", (0.0, 0.06, 0.0), blade, weapon)
    create_cylinder("WeaponGuard", (0.0, -0.16, 0.0), 0.22, 0.10, gold,
                    weapon, rotation=(math.radians(90.0), 0.0, 0.0))
    create_cylinder("WeaponGrip", (0.0, -0.34, 0.0), 0.07, 0.42, leather,
                    weapon)
    weapon.parent = bpy.data.objects["Arm_R"]
    weapon.matrix_parent_inverse = bpy.data.objects["Arm_R"].matrix_world.inverted()

    return root


def keyframe_object(obj, frame, location=None, rotation=None):
    if location is not None:
        obj.location = location
        obj.keyframe_insert(data_path="location", frame=frame)
    if rotation is not None:
        obj.rotation_euler = rotation
        obj.keyframe_insert(data_path="rotation_euler", frame=frame)


def create_action(obj, action_name, end_frame, keyframes):
    action = bpy.data.actions.new("%s_%s" % (action_name, obj.name))
    action.use_fake_user = True
    obj.animation_data_create()
    obj.animation_data.action = action
    for frame, location, rotation in keyframes:
        keyframe_object(obj, frame, location, rotation)
    obj.animation_data.action = None
    track = obj.animation_data.nla_tracks.new()
    track.name = action_name
    strip = track.strips.new(action_name, 1, action)
    strip.frame_start = 1
    strip.frame_end = end_frame
    strip.extrapolation = "NOTHING"


def make_animations(root):
    objects = {obj.name.lower(): obj for obj in root.children_recursive}
    base = {
        name: (obj.location.copy(), obj.rotation_euler.copy())
        for name, obj in objects.items()
    }

    for name in ["torso", "head", "arm_l", "arm_r", "weapon"]:
        obj = objects[name]
        loc, rot = base[name]
        create_action(obj, "idle", 45, [
            (1, loc, rot),
            (23, loc + Vector((0.0, 0.025, 0.0)), rot),
            (45, loc, rot),
        ])

    for name in ["arm_l", "arm_r", "thigh_l", "thigh_r", "shin_l", "shin_r",
                 "boot_l", "boot_r", "torso", "weapon"]:
        obj = objects[name]
        loc, rot = base[name]
        if name in ["arm_l", "thigh_l", "shin_l", "boot_l"]:
            sign = -1.0
        elif name in ["arm_r", "thigh_r", "shin_r", "boot_r"]:
            sign = 1.0
        else:
            sign = 0.0
        if name.startswith("arm") or name.startswith("thigh") or name.startswith("shin") or name.startswith("boot"):
            swing = (rot.x + sign * 0.30, rot.y, rot.z)
            reverse = (rot.x - sign * 0.30, rot.y, rot.z)
        else:
            swing = rot
            reverse = rot
        create_action(obj, "arm-swing", 40, [
            (1, loc, rot),
            (10, loc, swing),
            (20, loc, rot),
            (30, loc, reverse),
            (40, loc, rot),
        ])

    for name in ["arm_r", "weapon", "torso"]:
        obj = objects[name]
        loc, rot = base[name]
        if name == "arm_r":
            frames = [
                (1, loc, rot),
                (12, loc, (rot.x - 0.70, rot.y, rot.z)),
                (24, loc, (rot.x + 0.55, rot.y, rot.z)),
                (36, loc, (rot.x - 0.38, rot.y, rot.z)),
                (48, loc, rot),
            ]
        elif name == "weapon":
            frames = [
                (1, loc, rot),
                (12, loc, (rot.x, rot.y, rot.z - 1.15)),
                (24, loc, (rot.x, rot.y, rot.z + 0.72)),
                (36, loc, (rot.x, rot.y, rot.z - 0.48)),
                (48, loc, rot),
            ]
        else:
            frames = [
                (1, loc, rot),
                (12, loc, (rot.x - 0.10, rot.y, rot.z)),
                (24, loc, (rot.x + 0.08, rot.y, rot.z)),
                (48, loc, rot),
            ]
        create_action(obj, "weapon-raise", 48, frames)


def export_model():
    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_PATH,
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_action_filter=True,
        export_force_sampling=True,
        export_frame_range=True,
        export_frame_step=1,
        export_yup=True,
        export_apply=True,
        export_skins=True,
        export_morph=True,
        export_normals=True,
        export_tangents=True,
        export_texcoords=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    print("NEW_WARRIOR_EXPORT_PASS:", OUTPUT_PATH)


def main():
    clear_scene()
    root = make_warrior()
    make_animations(root)
    export_model()


main()
