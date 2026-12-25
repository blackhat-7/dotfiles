{ pkgs, ... }:

let
  python = pkgs.python3.withPackages (ps: [ ps.aiohttp ]);
  three = pkgs.fetchurl {
    url = "https://registry.npmjs.org/three/-/three-0.188.0.tgz";
    hash = "sha256-aoMeUBl05SiI6ZbvfwLdbk2WTkaXF/MXEkmhQEnYuNk=";
  };
  viewer = pkgs.runCommand "blender-viewer.js" { nativeBuildInputs = [ pkgs.esbuild ]; } ''
    mkdir -p node_modules/three
    tar -xzf ${three} -C node_modules/three --strip-components=1
    cp ${./camera.js} camera.js
    esbuild camera.js --bundle --format=esm --minify --outfile="$out"
  '';
in
{
  xdg.configFile."blender/5.2/scripts/startup/blender_preview.py".source = ./preview.py;

  xdg.desktopEntries.aperture = {
    name = "Aperture — Blender Previews";
    exec = "/usr/bin/xdg-open http://100.64.0.1:47291/";
    icon = "blender";
    categories = [
      "Graphics"
      "Viewer"
    ];
  };

  systemd.user.services.blender-preview = {
    Unit.Description = "Blender previews on the home tailnet";
    Service = {
      ExecStart = "${python}/bin/python ${./server.py} ${./index.html} ${viewer} ${./orbit.py}";
      Restart = "on-failure";
      RestartSec = "10s";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      PrivateTmp = true;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
