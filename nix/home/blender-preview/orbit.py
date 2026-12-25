"""Render a camera angle in a separate Blender process without saving the scene."""
import math
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

output = sys.argv[-9]
x, y, z, qx, qy, qz, qw, fov = map(float, sys.argv[-8:])
scene = bpy.context.scene
view = scene.camera.copy()
scene.collection.objects.link(view)
view.animation_data_clear()
view.constraints.clear()
view.parent = None
# glTF uses Y up. Blender uses Z up. Both cameras look along local -Z.
pose = Matrix.LocRotScale(Vector((x, y, z)), Quaternion((qw, qx, qy, qz)), None)
view.matrix_world = Matrix.Rotation(math.pi / 2, 4, "X") @ pose
view.data = scene.camera.data.copy()
view.data.animation_data_clear()
view.data.type = 'PERSP'
view.data.sensor_fit = 'VERTICAL'
view.data.shift_x = view.data.shift_y = 0
view.data.lens = view.data.sensor_height / (2 * math.tan(math.radians(fov) / 2))
scene.camera = view

if scene.render.engine == "CYCLES":
    cycles = bpy.context.preferences.addons["cycles"].preferences
    cycles.compute_device_type = "OPTIX"
    cycles.refresh_devices()
    for device in cycles.devices:
        device.use = device.type == "OPTIX" and "4070" in device.name
    scene.cycles.device = "GPU"

bpy.ops.render.render()
scene.render.image_settings.media_type = 'IMAGE'
scene.render.image_settings.file_format = 'PNG'
bpy.data.images["Render Result"].save_render(output, scene=scene)
