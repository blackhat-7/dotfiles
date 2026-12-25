{ pkgs, ... }:

let
  python = pkgs.python3.withPackages (ps: [ ps.aiohttp ]);
  viewer = pkgs.fetchurl {
    url = "https://cdn.jsdelivr.net/npm/@google/model-viewer@4.4.0/dist/model-viewer.min.js";
    hash = "sha256-GLLnEQNapHBe4oFTClXcIzj/Be7T1wrhbVQQUoKnXtU=";
  };
in
{
  xdg.configFile."blender/5.2/scripts/startup/blender_preview.py".source = ./preview.py;

  systemd.user.services.blender-preview = {
    Unit.Description = "Blender previews on the home tailnet";
    Service = {
      ExecStart = "${python}/bin/python ${./server.py} ${./index.html} ${viewer}";
      Restart = "on-failure";
      RestartSec = "10s";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
