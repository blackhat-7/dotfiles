"""Publish completed Blender outputs, or run publish-render on an existing file."""
import json
import sys
import tempfile
from pathlib import Path
from urllib.parse import quote

REFERENCES = Path.home() / ".local/state/blender-preview"
TYPES = {
    ".png": "image/png",
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".webp": "image/webp",
    ".mp4": "video/mp4",
}


def publish(path, name=None):
    source = path.resolve(strict=True)
    ext = source.suffix.lower()
    if ext not in TYPES or not source.is_file():
        raise ValueError("Choose a PNG, JPEG, WebP or MP4 file.")
    name = name or source.stem
    info = source.stat()
    REFERENCES.mkdir(mode=0o700, parents=True, exist_ok=True)
    target = REFERENCES / (name + ext + ".json")
    with tempfile.TemporaryDirectory(dir=REFERENCES) as tmp:
        record = Path(tmp) / "source"
        record.write_text(json.dumps([str(source), info.st_dev, info.st_ino]))
        record.replace(target)
    print("http://pc:47291/?project=" + quote(name, safe=""))


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit("Usage: publish-render FILE ...")
    for arg in sys.argv[1:]:
        publish(Path(arg))
elif __name__ == "blender_preview":
    import bpy
    from bpy.app.handlers import persistent

    def candidates(scene):
        settings = scene.render
        if not settings.is_movie_format:
            path = Path(bpy.path.abspath(settings.filepath))
            if settings.use_file_extension:
                path = Path(bpy.path.ensure_ext(str(path), settings.file_extension))
            yield path
        yield Path(settings.frame_path())

    @persistent
    def start(scene):
        # A viewport render may never write a file. Don't publish an older image.
        before.clear()
        for path in candidates(scene):
            if path.is_file():
                before[path] = path.stat().st_mtime_ns

    @persistent
    def finish(scene):
        for path in candidates(scene):
            if (path.suffix.lower() in TYPES and path.is_file()
                    and path.stat().st_mtime_ns != before.get(path)):
                publish(path)
                break

    before = {}

    def register():
        bpy.app.handlers.render_init.append(start)
        bpy.app.handlers.render_complete.append(finish)

    def unregister():
        bpy.app.handlers.render_init.remove(start)
        bpy.app.handlers.render_complete.remove(finish)
