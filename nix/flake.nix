{
  description = "Linux Nix configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    paseo.url = "github:getpaseo/paseo/v0.21.4";

    nixpkgs-gcloud.url = "github:NixOS/nixpkgs/6dedf69f94d03cbe7bdde106f2d4c23ae2a853bf";

    # Temp pin: reva 7.3.2 fixes the ghidra extension build under openjdk25.
    # Drop once nixos-unstable carries pkgs/by-name/gh/ghidra/extensions/reva >= 7.3.2.
    nixpkgs-ghidra.url = "github:NixOS/nixpkgs/f6bf2e76bbfd1fcbd908b2f26a837e81a1674537";

    readonly-bash = {
      url = "github:blackhat-7/readonly-bash/main";
      flake = false;
    };

    ai-harnesses = {
      url = "github:blackhat-7/ai-harnesses/main";
      inputs.readonly-bash.follows = "readonly-bash";
    };

    tmux-agent-radar = {
      url = "github:blackhat-7/tmux-agent-radar/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    tmux-claude-usage = {
      url = "github:blackhat-7/tmux-claude-usage/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rex.url = "https://pkgs.superlogical.com/rex/nix/preview.tar.gz";

    system-manager.url = "github:numtide/system-manager";

    nix-index-database = {
      url = "github:Mic92/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      system-manager,
      ...
    }@inputs:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;

      nixpkgsFor = forAllSystems (
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
          overlays = [
            (final: prev: {
              ghidra = inputs.nixpkgs-ghidra.legacyPackages.${system}.ghidra;
            })
          ];
        }
      );

      gcloudPkgs = import inputs.nixpkgs-gcloud {
        system = "x86_64-linux";
        config.allowUnfree = true;
      };

      username = "illusion";

    in
    {
      # Home Manager configuration for Linux
      homeConfigurations.${username} = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgsFor.x86_64-linux;
        extraSpecialArgs = { inherit inputs gcloudPkgs; };
        modules = [
          ./home
          {
            home.username = username;
            home.homeDirectory = "/home/${username}";
            nixpkgs.config.allowUnfree = true;
          }
        ];
      };

      # Headless Raspberry Pi
      homeConfigurations.rpi = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgsFor.aarch64-linux;
        modules = [
          ./rpi/home.nix
          {
            home.username = username;
            home.homeDirectory = "/home/${username}";
          }
        ];
      };

      # System configuration with system-manager
      systemConfigs.illusionPC = system-manager.lib.makeSystemConfig {
        modules = [
          ./linux
          {
            nixpkgs = {
              config.allowUnfree = true;
              hostPlatform = "x86_64-linux";
            };
            system-manager.allowAnyDistro = true;
            users.mutableUsers = true;
          }
        ];
      };

      packages.x86_64-linux = {
        system-manager = system-manager.packages.x86_64-linux.default;
        home-manager = home-manager.packages.x86_64-linux.home-manager;
      };

      systemConfigs.rpi = system-manager.lib.makeSystemConfig {
        modules = [
          ./rpi/system.nix
          {
            nixpkgs.hostPlatform = "aarch64-linux";
            system-manager.allowAnyDistro = true;
          }
        ];
      };

      packages.aarch64-linux = {
        system-manager = system-manager.packages.aarch64-linux.default;
        home-manager = home-manager.packages.aarch64-linux.home-manager;
      };

      # Development shells
      devShells = forAllSystems (system: {
        default = nixpkgsFor.${system}.mkShell {
          packages = with nixpkgsFor.${system}; [ nixfmt ];
        };
      });
    };
}
