{ pkgs, ... }:

let
  # The virtual screen owns Blender's lifetime. Reconnecting or restarting
  # Sunshine must never close a working scene.
  environment = [
    "DISPLAY=:117"
    "XAUTHORITY=%t/moonlight/Xauthority"
    "XDG_SESSION_TYPE=x11"
  ];
  display = {
    Requires = [ "moonlight-display.service" ];
    After = [ "moonlight-display.service" ];
  };
  client = pkgs.writeShellScript "moonlight-window-manager" ''
    /usr/bin/xset s off
    /usr/bin/systemd-notify --ready
    exec ${pkgs.openbox}/bin/openbox
  '';
  startDisplay = pkgs.writeShellScript "moonlight-display" ''
    set -eu
    umask 077
    touch "$XAUTHORITY"
    /usr/bin/xauth add "$DISPLAY" . "$(/usr/bin/mcookie)"
    exec /usr/bin/xinit ${client} -- /usr/bin/Xvnc "$DISPLAY" \
      -auth "$XAUTHORITY" -nolisten tcp -geometry 1920x1080 \
      -rendernode /dev/dri/by-path/pci-0000:00:02.0-render \
      -rfbport -1 -rfbunixpath "$XDG_RUNTIME_DIR/moonlight/vnc"
  '';
  input =
    pkgs.runCommandCC "moonlight-input.so"
      {
        buildInputs = [
          pkgs.libevdev
          pkgs.libx11
          pkgs.libxi
          pkgs.libxext
          pkgs.libxtst
        ];
        nativeBuildInputs = [ pkgs.pkg-config ];
      }
      ''
        $CC -shared -fPIC -O2 -Wall -Werror ${./input.c} -o "$out" \
          $(pkg-config --cflags --libs libevdev xtst x11) -lm
      '';
  apps = pkgs.writeText "moonlight-apps.json" (
    builtins.toJSON {
      env = { };
      apps = [
        {
          name = "Blender";
          detached = [ "/usr/bin/systemctl --user start blender-remote.service" ];
        }
        { name = "Desktop"; }
      ];
    }
  );
in
{
  systemd.user.services.moonlight-display = {
    Unit.Description = "Private accelerated X11 display for Moonlight";
    Service = {
      Type = "notify";
      NotifyAccess = "all";
      Environment = environment;
      UnsetEnvironment = [ "WAYLAND_DISPLAY" ];
      RuntimeDirectory = "moonlight";
      RuntimeDirectoryMode = "0700";
      ExecStart = startDisplay;
    };
  };

  systemd.user.services.blender-remote = {
    Unit = display // {
      Description = "Blender on the Moonlight display";
    };
    Service = {
      Environment = environment;
      UnsetEnvironment = [ "WAYLAND_DISPLAY" ];
      ExecStart = "%h/.nix-profile/bin/blender --disable-autoexec --window-maximized";
    };
  };

  systemd.user.services.moonlight-sunshine = {
    Unit = display // {
      Description = "Sunshine for the private Blender display";
      Conflicts = [ "sunshine.service" ];
    };
    Service = {
      Environment = environment;
      UnsetEnvironment = [ "WAYLAND_DISPLAY" ];
      NoNewPrivileges = true;
      InaccessiblePaths = [
        "-/dev/uinput"
        "-/dev/uhid"
      ];
      # Scope the X11 input backend to Sunshine alone, never its children.
      ExecStart =
        "/lib64/ld-linux-x86-64.so.2 --preload ${input} /usr/bin/sunshine"
        + " capture=x11 encoder=nvenc system_tray=disabled controller=disabled"
        + " native_pen_touch=disabled high_resolution_scrolling=disabled file_apps=${apps}";
      Restart = "on-failure";
      RestartSec = "5s";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
