"""Blender startup hook and background exporter for the private gallery."""
import shutil
import subprocess
import tempfile
from pathlib import Path

import bpy
from bpy.app.handlers import persistent

GALLERY = Path.home() / "Blender" / "Previews"


def project():
    return Path(bpy.data.filepath).stem or "Untitled"


def simplify_noise_colors():
    # glTF drops procedural color ramps. Sample the middle of the noise range
    # in the disposable export process, keeping the saved Blender file intact.
    for material in bpy.data.materials:
        tree = material.node_tree
        if not tree:
            continue
        for node in tree.nodes:
            if node.type != "BSDF_PRINCIPLED":
                continue
            color = node.inputs["Base Color"]
            if not color.is_linked:
                continue
            ramp = color.links[0].from_node
            if ramp.type == "VALTORGB" and any(
                link.from_node.type == "TEX_NOISE" for link in ramp.inputs["Fac"].links
            ):
                color.default_value = ramp.color_ramp.evaluate(0.5)
                tree.links.remove(color.links[0])


def export_models():
    source = Path(bpy.data.filepath)
    saved_at = source.stat().st_mtime_ns
    # Stage both files outside the gallery listing until the exporters finish.
    GALLERY.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=GALLERY) as tmp:
        # Keep the original scene on disk. Only the gallery service reads this path.
        reference = Path(tmp) / (project() + ".scene")
        if bpy.context.scene.camera and source.stat().st_mtime_ns == saved_at:
            reference.write_text(str(source))
            reference.replace(GALLERY / reference.name)
        glb = Path(tmp) / (project() + ".glb")
        usd = glb.with_suffix(".usdz")
        bpy.ops.wm.usd_export(
            filepath=str(usd), export_lights=False, export_cameras=False,
            export_custom_properties=False, generate_materialx_network=False,
        )
        simplify_noise_colors()
        bpy.ops.export_scene.gltf(
            filepath=str(glb), use_visible=True, export_apply=True,
            export_format="GLB", export_extras=False, export_cameras=True,
        )
        if Path(bpy.data.filepath).stat().st_mtime_ns == saved_at:
            glb.replace(GALLERY / glb.name)
            usd.replace(GALLERY / usd.name)


@persistent
def publish_save(filepath):
    if filepath and filepath.endswith(".blend"):
        subprocess.Popen([
            bpy.app.binary_path, "-b", "--disable-autoexec", filepath,
            "--python-exit-code", "1", "-P", __file__,
        ])


@persistent
def publish_render(scene):
    settings = scene.render
    GALLERY.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=GALLERY) as tmp:
        if settings.is_movie_format:
            source = Path(settings.frame_path())
            if source.suffix.lower() != ".mp4" or not source.is_file():
                return
            output = Path(tmp) / (project() + ".mp4")
            shutil.copyfile(source, output)
        else:
            result = bpy.data.images.get("Render Result")
            if not result or settings.file_extension.lower() not in {".png", ".jpg", ".webp"}:
                return
            output = Path(tmp) / (project() + settings.file_extension)
            result.save_render(str(output), scene=scene)
        output.replace(GALLERY / output.name)


def register():
    bpy.app.handlers.save_post.append(publish_save)
    bpy.app.handlers.render_complete.append(publish_render)


def unregister():
    bpy.app.handlers.save_post.remove(publish_save)
    bpy.app.handlers.render_complete.remove(publish_render)


if __name__ == "__main__":
    export_models()
