import asyncio
import math
import sys
import tempfile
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


def scene_path(name):
    reference = ROOT / (name + ".scene")
    if reference.parent != ROOT or reference.is_symlink() or not reference.is_file():
        return None
    path = Path(reference.read_text())
    if (path.is_absolute() and path.name == name + ".blend" and path.is_file()
            and path.stat().st_mtime_ns <= reference.stat().st_mtime_ns):
        return path


render_lock = asyncio.Lock()


async def orbit(request):
    if request.headers.get("Origin") != f"http://{request.host}" or request.content_type != "application/json":
        raise web.HTTPForbidden()
    name = request.match_info["name"]
    source = scene_path(name)
    if not source:
        raise web.HTTPNotFound()
    try:
        data = await request.json()
        position = [float(v) for v in data["position"]]
        rotation = [float(v) for v in data["rotation"]]
        fov = float(data["fov"])
    except (KeyError, TypeError, ValueError, OverflowError):
        raise web.HTTPBadRequest()
    if (len(position) != 3 or not all(abs(v) <= 1e7 for v in position)
            or len(rotation) != 4 or not math.isclose(math.hypot(*rotation), 1, abs_tol=1e-5)
            or not 1 <= fov <= 175):
        raise web.HTTPBadRequest()
    if render_lock.locked():
        raise web.HTTPConflict()
    async with render_lock:
        return await render_angle(source, [*position, *rotation, fov])


async def render_angle(source, pose):
    with tempfile.TemporaryDirectory() as tmp:
        output = Path(tmp) / "view.png"
        process = await asyncio.create_subprocess_exec(
            Path.home() / ".nix-profile/bin/blender", "--factory-startup", "-b",
            "--disable-autoexec", source, "--python-exit-code", "1", "-P",
            sys.argv[3], "--", output, *map(str, pose),
        )
        try:
            if await process.wait() or not output.is_file():
                raise web.HTTPInternalServerError()
        finally:
            if process.returncode is None:
                process.kill()
                await process.wait()
        return web.Response(body=output.open("rb"), content_type="image/png")


async def library(request):
    files = {}
    if ROOT.exists():
        for path in ROOT.iterdir():
            if published(path):
                files.setdefault(path.stem, {})[path.suffix[1:]] = str(path.stat().st_mtime_ns)
    for name, versions in files.items():
        if source := scene_path(name):
            versions["scene"] = str(source.stat().st_mtime_ns)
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


app = web.Application(middlewares=[private], client_max_size=1024)
app.add_routes([web.post("/orbit/{name}", orbit), web.get("/", index), web.get("/viewer.js", viewer),
                web.get("/library", library), web.get("/media/{name}", media)])
web.run_app(app, host=ADDRESS, port=PORT, handler_cancellation=True)
