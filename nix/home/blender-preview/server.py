import sys
from pathlib import Path

from aiohttp import web

ROOT = Path.home() / "Blender" / "Previews"
TYPES = {
    ".glb": "model/gltf-binary",
    ".usdz": "model/vnd.usdz+zip",
    ".png": "image/png",
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".webp": "image/webp",
    ".mp4": "video/mp4",
}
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


def published(path):
    return (path.parent == ROOT and not path.name.startswith(".")
            and path.suffix in TYPES and not path.is_symlink() and path.is_file())


async def library(request):
    files = {}
    if ROOT.exists():
        for path in ROOT.iterdir():
            if published(path):
                files.setdefault(path.stem, {})[path.suffix[1:]] = str(path.stat().st_mtime_ns)
    return web.json_response(files)


async def media(request):
    path = ROOT / request.match_info["name"]
    if not published(path):
        raise web.HTTPNotFound()
    return web.FileResponse(path, headers={"Content-Type": TYPES[path.suffix]})


async def index(request):
    return web.FileResponse(sys.argv[1], headers={
        "Content-Type": "text/html; charset=utf-8",
        "Content-Security-Policy": "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'unsafe-inline'; img-src 'self' data: blob:; connect-src 'self' blob:; worker-src blob:; frame-ancestors 'none'",
    })


async def viewer(request):
    return web.FileResponse(sys.argv[2], headers={"Content-Type": "text/javascript"})


app = web.Application(middlewares=[private])
app.add_routes([web.get("/", index), web.get("/viewer.js", viewer),
                web.get("/library", library), web.get("/media/{name}", media)])
web.run_app(app, host=ADDRESS, port=PORT)
