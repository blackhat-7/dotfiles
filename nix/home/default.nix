{
  pkgs,
  config,
  lib,
  gcloudPkgs,
  inputs,
  ...
}:

let
  webcamPython = pkgs.python3.withPackages (p: [ p.numpy p.opencv4 ]);
  webcamFaceModel = pkgs.fetchurl {
    url = "https://media.githubusercontent.com/media/opencv/opencv_zoo/48b10fa505aeb51fbd127fc60a5c660040e823b7/models/face_detection_yunet/face_detection_yunet_2023mar.onnx";
    hash = "sha256-jyOD5N08+7RVPqhxgQf8BCMhDclk+fQoBgSATtJVL6Q=";
  };
  webcamMode = "${config.xdg.stateHome}/iphone-webcam-mode";
  paseo = inputs.paseo.packages.${pkgs.stdenv.hostPlatform.system}.paseo;
  genmedia =
    if pkgs ? genmedia then
      pkgs.genmedia
    else
      pkgs.callPackage ../../pkgs/genmedia.nix { };
in
{
  imports = [
    ./programs
    ./blender-preview
    ../../home-modules/paseo-plugins.nix
    inputs.ai-harnesses.homeManagerModules.default
    inputs.rex.homeManagerModules.default
  ];

  # Rex server, reachable from the Mac app at https://rex-pc.<tailnet>.ts.net.
  services.rex = {
    enable = true;
    tailscale.enable = true;
    tailscale.hostname = "rex-pc";
  };
  # ~/.ssh/config is hand-managed, so the guard can't be added through programs.ssh.
  programs.rex.sshGuard = false;

  aiHarnesses.mode = "auto";
  aiHarnesses.omp.autoMode = false;
  aiHarnesses.mcp.browserHost = "macbook";
  aiHarnesses.pi.disabledPackages = [ "npm:pi-lean-ctx" ];
  aiHarnesses.pi.localModelBaseUrl = "http://127.0.0.1:6868";
  aiHarnesses.pi.localSideBaseUrl = "http://127.0.0.1:6869";
  home.stateVersion = "23.11";

  # All packages consolidated
  home.packages = with pkgs; [
    # Common packages
    neovim
    fastfetch
    exiftool
    tailscale
    (lib.hiPrio python313)
    python313Packages.pip
    golangci-lint
    (lib.hiPrio nodejs_24)
    paseo
    (callPackage ../../pkgs/blender.nix { })
    (callPackage ../../pkgs/paseo-desktop.nix { })
    (callPackage ../../pkgs/cs2-check.nix { })
    (callPackage ../../pkgs/game-mode.nix { })
    tree-sitter
    gopls
    tmux
    rustup
    git
    ffmpeg_6-headless
    exempi
    jq
    curl
    dtach
    uv
    genmedia

    # Linux-specific packages
    firefox
    cowsay
    wine
    (gcloudPkgs.google-cloud-sdk.withExtraComponents [
      gcloudPkgs.google-cloud-sdk.components.kubectl
      gcloudPkgs.google-cloud-sdk.components.gke-gcloud-auth-plugin
    ])
    docker
    just
    jdk21
    github-copilot-cli
    gemini-cli
    dbeaver-bin
    google-cloud-sql-proxy
    geeqie
    discord
    vi-mongo
    vicinae
    wl-clipboard
    ydotool # agents click and type on the desktop
    gcloudPkgs.mongodb-compass
    # element-desktop
    gitleaks
    libnotify # notify-send for Claude/Pi hook notifications
    ddcutil # DDC/CI control for external monitor brightness
    ghidra
  ];

  home.sessionPath = [
    "$HOME/.local/bin"
    "$HOME/.npm-global/bin"
  ];

  home.sessionVariables = {
    NPM_CONFIG_PREFIX = "$HOME/.npm-global";
  };

  home.file.".local/bin/img" = {
    source = ../../scripts/img;
    executable = true;
  };

  home.file.".local/bin/img-local-setup" = {
    source = ../../scripts/img-local-setup;
    executable = true;
  };

  home.file.".local/bin/img-local-server" = {
    source = ../../scripts/img-local-server;
    executable = true;
  };

  home.file.".local/bin/img-serve" = {
    source = ../../scripts/img-serve;
    executable = true;
  };

  home.file.".local/bin/anime_vid_setup" = {
    source = ../../scripts/anime_vid_setup;
    executable = true;
  };

  home.file.".local/bin/anime_vid_server" = {
    source = ../../scripts/anime_vid_server;
    executable = true;
  };

  home.file.".local/bin/monitor-brightness" = {
    source = ../../scripts/monitor-brightness;
    executable = true;
  };

  # Git configuration
  programs.git = {
    enable = true;
    settings = {
      user.name = "blackhat-7";
      user.email = "palshaunak7@gmail.com";
      core.hooksPath = "~/.githooks";
    };
    signing.format = null;
  };

  home.file.".githooks/pre-commit" = {
    executable = true;
    text = ''
      #!/usr/bin/env bash
      exec gitleaks protect --staged --verbose --config "$HOME/.config/gitleaks/config.toml"
    '';
  };

  home.file.".config/gitleaks/config.toml" = {
    text = ''
      [extend]
      useDefault = true

      [[rules]]
      description = "Chutes API Key"
      id = "chutes-api-key"
      regex = 'cpk_[0-9a-f]{32}\.[0-9a-f]{32}\.[0-9a-zA-Z]{32}'
      tags = ["api", "chutes"]

      [[rules]]
      description = "DeepSeek API Key"
      id = "deepseek-api-key"
      regex = 'sk-[a-f0-9]{32}'
      tags = ["api", "deepseek"]

      [[rules]]
      description = "GLHF API Key"
      id = "glhf-api-key"
      regex = 'glhf_[a-f0-9]{32}=?'
      tags = ["api", "glhf"]

      [[rules]]
      description = "Groq API Key"
      id = "groq-api-key"
      regex = 'gsk_[a-zA-Z0-9]{52}'
      tags = ["api", "groq"]

      [[rules]]
      description = "Jina AI API Key"
      id = "jina-api-key"
      regex = 'jina_[a-zA-Z0-9]{60}'
      tags = ["api", "jina"]

      [[rules]]
      description = "NanoGPT API Key"
      id = "nanogpt-api-key"
      regex = 'sk-nano-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'
      tags = ["api", "nanogpt"]

      [[rules]]
      description = "OpenRouter API Key"
      id = "openrouter-api-key"
      regex = 'sk-or-v1-[a-f0-9]{64}'
      tags = ["api", "openrouter"]

      [[rules]]
      description = "Tavily API Key"
      id = "tavily-api-key"
      regex = 'tvly-[a-z]+-[A-Za-z0-9]{32}'
      tags = ["api", "tavily"]

      [[rules]]
      description = "RunPod API Key"
      id = "runpod-api-key"
      regex = 'rpa_[A-Za-z0-9]{44,}'
      tags = ["api", "runpod"]
    '';
  };

  # Shell configuration
  programs.bash = {
    enable = true;
    enableCompletion = true;
    shellAliases = {
      ll = lib.mkForce "ls -la";
      ".." = "cd ..";
    };
  };

  programs.fish = {
    enable = true;
    interactiveShellInit = ''
      set fish_greeting # Disable greeting
    '';
    shellAliases = {
      ll = lib.mkForce "ls -la";
      ".." = "cd ..";
    };
  };

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  # Linux-specific activation
  # sudo without a terminal cannot prompt, and PAM counts that as a failed
  # attempt -- three non-interactive switches in a row trip faillock and lock
  # the account out. Skip instead, and note it.
  home.activation.noisetorch-caps = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ -t 0 ]; then
      /usr/bin/sudo ${pkgs.libcap}/bin/setcap 'CAP_SYS_RESOURCE+ep' "${pkgs.noisetorch}/bin/noisetorch"
    else
      echo "noisetorch-caps: no terminal for sudo, skipping setcap"
    fi
  '';

  # Enable generic Linux target
  targets.genericLinux.enable = true;

  # XDG configuration
  xdg.enable = true;

  # Systemd user services
  home.file.".local/bin/webcam".source = pkgs.writeShellScript "webcam" ''
    set -e
    case "$*" in
      auto|portrait|landscape) ;;
      *) echo "Usage: webcam auto|portrait|landscape" >&2; exit 2 ;;
    esac
    echo "$1" > "${webcamMode}"
    /usr/bin/systemctl --user restart iphone-webcam.service
  '';

  systemd.user.services.iphone-webcam = {
    Unit.Description = "Stream the iPhone camera when DroidCam is open";
    Service = {
      ExecStart = pkgs.writeShellScript "iphone-webcam" ''
        set -eo pipefail
        mode=auto
        if [[ -f "${webcamMode}" ]]; then read -r mode < "${webcamMode}"; fi
        size=640x480
        if [[ $mode == portrait ]]; then size=480x640; fi
        # Wait for this phone to advertise DroidCam, even if its address changes.
        while IFS=';' read -r event interface protocol name type domain host address port txt; do
          if [[ $event == = && $protocol == IPv4 && $host == Shaunaks-iPhone-2.local ]]; then
            # Release the previous camera format before changing modes.
            ${pkgs.v4l-utils}/bin/v4l2-ctl -d /dev/video10 -c keep_format=0
            # An open reader pins the old size. Let systemd retry after it closes.
            if read -r format < /sys/class/video4linux/video10/format && [[ $format != *:"$size"@* ]]; then
              exit 0
            fi
            ${webcamPython}/bin/python ${./webcam.py} "$address" "$port" "$mode" ${webcamFaceModel} | \
              ${pkgs.ffmpeg_6-headless}/bin/ffmpeg -loglevel error -f rawvideo -pix_fmt yuv420p \
                -video_size "$size" -framerate 30 -i pipe:0 -c:v copy -f v4l2 /dev/video10
            exit 0
          fi
        done < <(${pkgs.avahi}/bin/avahi-browse -rp _droidcamobs._tcp)
      '';
      Restart = "always";
      RestartSec = "3s";
    };
    Install.WantedBy = [ "default.target" ];
  };

  systemd.user.services.opencode-web = {
    Unit.Description = "OpenCode Web";

    Service = {
      ExecStart = "${config.home.homeDirectory}/.npm-global/bin/opencode web --hostname 0.0.0.0";
      WorkingDirectory = config.home.homeDirectory;
      Restart = "always";
      RestartSec = "3s";
    };

    Install.WantedBy = [ "default.target" ];
  };

  systemd.user.services.paseo = {
    Unit.Description = "Paseo daemon";

    Service = {
      ExecStart = "${paseo}/bin/paseo daemon run";
      Environment = [
        # systemd ignores home.sessionPath; agent CLIs like pi live in ~/.npm-global/bin.
        "PATH=${config.home.homeDirectory}/.npm-global/bin:${config.home.homeDirectory}/.local/bin:${config.home.homeDirectory}/.nix-profile/bin:/usr/local/bin:/usr/bin"
      ];
      WorkingDirectory = config.home.homeDirectory;
      Restart = "always";
      RestartSec = "3s";
    };

    Install.WantedBy = [ "default.target" ];
  };

  # Needs /dev/uinput, which udev grants only to the user at the active seat.
  systemd.user.services.ydotoold = {
    Unit = {
      Description = "ydotool input daemon";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };

    Service = {
      ExecStart = "${pkgs.ydotool}/bin/ydotoold";
      Restart = "always";
      RestartSec = "3s";
    };

    Install.WantedBy = [ "graphical-session.target" ];
  };

  systemd.user.services.vicinae = {
    Unit = {
      Description = "Vicinae Launcher Server";
      PartOf = [ "graphical-session.target" ];
    };

    Service = {
      ExecStart = "${pkgs.vicinae}/bin/vicinae server";
      Restart = "on-failure";
      RestartSec = "3s";
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };

  # Minerva learning app (~/Documents/projects/minerva): speech, app, HTTPS on the tailnet.
  systemd.user.services.speaches = {
    Unit = {
      Description = "speaches — local speech-to-text and text-to-speech for Minerva";
      After = [ "network.target" ];
    };

    Service = {
      WorkingDirectory = "%h/.local/share/voice/speaches";
      EnvironmentFile = "%h/.local/share/voice/speaches.env";
      ExecStart = "%h/.local/share/voice/speaches/.venv/bin/uvicorn --factory speaches.main:create_app";
      Restart = "on-failure";
      Nice = 5;
    };

    Install.WantedBy = [ "default.target" ];
  };

  systemd.user.services.minerva = {
    Unit = {
      Description = "Minerva — learning app (API + web UI on :8765)";
      After = [
        "network.target"
        "speaches.service"
      ];
    };

    Service = {
      WorkingDirectory = "%h/Documents/projects/minerva/backend";
      # Minerva runs `codex exec` (or `claude -p`) with your own login, so they and `uv` must be on PATH.
      Environment = [
        "PATH=%h/.local/bin:%h/.npm-global/bin:%h/.nix-profile/bin:/usr/local/bin:/usr/bin"
      ];
      ExecStart = "uv run --frozen minerva";
      Restart = "on-failure";
    };

    Install.WantedBy = [ "default.target" ];
  };

  systemd.user.services.caddy-minerva = {
    Unit = {
      Description = "Caddy — HTTPS for Minerva on the tailnet (https://minerva.immortal.cx:8443)";
      After = [
        "network-online.target"
        "minerva.service"
      ];
    };

    Service = {
      EnvironmentFile = "%h/.config/minerva/cloudflare.env";
      ExecStart = "%h/.local/bin/caddy run --config %h/Documents/projects/minerva/deploy/Caddyfile --adapter caddyfile";
      Restart = "on-failure";
    };

    Install.WantedBy = [ "default.target" ];
  };

  # Rootless Docker: the system daemon needs the `docker` group, which is root for any process
  # running as this user, AI agents included. Docker Desktop stays the default CLI context.
  systemd.user.services.docker = {
    Unit.Description = "Docker (rootless)";

    Service = {
      ExecStart = "${pkgs.docker}/bin/dockerd-rootless";
      # newuidmap/newgidmap must be the system's setuid binaries.
      Environment = [ "PATH=/usr/bin" ];
      Type = "notify";
      NotifyAccess = "all";
      Delegate = true;
      KillMode = "mixed";
      Restart = "always";
    };

    Install.WantedBy = [ "default.target" ];
  };

  # Nyx: the owner's private Discord front end for Paseo agents.
  systemd.user.services.nyx = {
    Unit = {
      Description = "Nyx Discord bot";
      Wants = [ "paseo.service" ];
      After = [ "paseo.service" ];
    };

    Service = {
      ExecStart = "${pkgs.nodejs}/bin/node %h/Documents/projects/nyx/nyx.js";
      Environment = [
        # sherpa-onnx and ffmpeg transcribe voice messages.
        "PATH=${pkgs.sherpa-onnx}/bin:${pkgs.ffmpeg}/bin:${config.home.homeDirectory}/.nix-profile/bin:/usr/bin"
        "NYX_OWNER_ID=265870338053636098"
      ];
      Restart = "always";
      RestartSec = "10s";
    };

    Install.WantedBy = [ "default.target" ];
  };

  # ./start rebuilds and clears stale sandbox containers, so boot runs it rather than
  # relying on compose's restart policy.
  systemd.user.services.birbot = {
    Unit = {
      Description = "Birbot Discord bot (docker compose stack)";
      Requires = [ "docker.service" ];
      After = [ "docker.service" ];
    };

    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      # The scripts need Arch's bash, docker CLI and compose plugin.
      Environment = [ "PATH=/usr/bin" ];
      ExecStart = "%h/Documents/projects/birbot/start";
      ExecStop = "%h/Documents/projects/birbot/stop";
      # A cold image build can take minutes.
      TimeoutStartSec = "15min";
    };

    Install.WantedBy = [ "default.target" ];
  };

  wayland.windowManager.hyprland.systemd.enable = true;
}
