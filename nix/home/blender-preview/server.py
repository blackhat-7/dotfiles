import json
from pathlib import Path

from aiohttp import web
from preview import REFERENCES, TYPES

ROOT = Path.home() / "Blender/Previews"
ADDRESS = "100.64.0.1"
PORT = 47291


@web.middleware
async def private(request, handler):
    if request.host not in {f"{name}:{PORT}" for name in ("pc", "pc.example.com", ADDRESS)}:
        raise web.HTTPForbidden()
    if not request.remote.startswith("100.64.0."):
        raise web.HTTPForbidden()
    response = await handler(request)
    response.headers["Cache-Control"] = "no-cache"
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["Cross-Origin-Resource-Policy"] = "same-origin"
    return response


def catalog():
    # Only explicit local registrations or regular files in the gallery are public.
    files = {}
    for path in ROOT.glob("*"):
        if not path.name.startswith(".") and path.suffix in TYPES and not path.is_symlink() and path.is_file():
            files[path.name] = path
    for record in REFERENCES.glob("*.json"):
        try:
            filename, device, inode = json.loads(record.read_text())
            path = Path(filename)
            info = path.stat()
            if (path.suffix.lower() in TYPES and path.is_absolute() and path.is_file()
                    and not path.is_symlink() and (info.st_dev, info.st_ino) == (device, inode)):
                files[record.stem] = path
        except (OSError, ValueError, TypeError):
            continue
    return files


async def library(request):
    files = {}
    for name, path in catalog().items():
        try:
            version = path.stat().st_mtime_ns
        except FileNotFoundError:
            continue
        stem, extension = name.rsplit(".", 1)
        files.setdefault(stem, {})[extension] = str(version)
    return web.json_response(files)


async def media(request):
    path = catalog().get(request.match_info["name"])
    if not path:
        raise web.HTTPNotFound()
    return web.FileResponse(path, headers={"Content-Type": TYPES[path.suffix.lower()]})


async def index(request):
    return web.FileResponse(Path(__file__).with_name("index.html"), headers={
        "Content-Type": "text/html; charset=utf-8",
        "Content-Security-Policy": "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'unsafe-inline'; frame-ancestors 'none'",
    })


app = web.Application(middlewares=[private])
app.add_routes([web.get("/", index), web.get("/library", library), web.get("/media/{name}", media)])
web.run_app(app, host=ADDRESS, port=PORT)
