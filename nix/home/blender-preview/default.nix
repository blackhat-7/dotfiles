{ pkgs, ... }:

let
  python = pkgs.python3.withPackages (ps: [ ps.aiohttp ]);
in
{
  xdg.configFile."blender/5.2/scripts/startup/blender_preview.py".source = ./preview.py;

  home.packages = [
    (pkgs.writeShellScriptBin "publish-render" ''
      exec ${pkgs.python3}/bin/python ${./preview.py} "$@"
    '')
  ];

  xdg.desktopEntries.blender-previews = {
    name = "Blender Previews";
    exec = "/usr/bin/xdg-open http://100.64.0.1:47291/";
    icon = "blender";
    categories = [
      "Graphics"
      "Viewer"
    ];
  };

  # Blender MCP needs a graphical session even when the PC is logged out.
  systemd.user.services.blender-remote = {
    Unit.Description = "On-demand Blender for MCP";
    Service = {
      UnsetEnvironment = [ "WAYLAND_DISPLAY" ];
      ExecStart = "/usr/bin/xvfb-run -a %h/.nix-profile/bin/blender --disable-autoexec";
    };
  };

  systemd.user.services.blender-preview = {
    Unit.Description = "Blender previews on the home tailnet";
    Service = {
      Environment = "PATH=${pkgs.ffmpeg_6-headless}/bin";
      ExecStart = "${python}/bin/python ${./.}/server.py";
      Restart = "on-failure";
      RestartSec = "10s";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
