{ config, pkgs, lib, ... }:

let
  github =
    owner: repo: rev: hash:
    pkgs.fetchFromGitHub { inherit owner repo rev hash; };

  stevecastaneda = github "stevecastaneda" "paseo-plugins" "bea6aeabfdccc736c592104868d3789158a6263b" "sha256-8Z+exBYwY0R6InbAlPLuuCeSb+Dh+fIk0rpaVb7WPZQ=";
  cafe = github "paseo-cafe" "paseo-cafe" "6ad8ac037921e32dd2b72b127d9d9b4733a9fecf" "sha256-dH3IDCfcjMuBRsKyag7DypuwRWUPfeXOycZzKocBHAw=";

  # Plugins with npm dependencies. Paseo runs their manifest `build` steps only
  # for Git/npm installs, so Nix does that work here.
  excalidraw = pkgs.buildNpmPackage {
    pname = "paseo-excalidraw";
    version = "0.1.0";
    src = github "lerenn" "paseo-excalidraw" "42e29c85f1e5ba7533473c2437e26265f48e73f6" "sha256-WfgaXxKAzlpvvrnd94Fw8G7oTxqAeZR5/2haCeOSmmI=";
    npmDepsHash = "sha256-K6H2IZNRPTIcnSi9vryyVHciMYSEejDtqQa5KppbZSw=";
    # The lockfile has unresolved peer conflicts; plain `npm ci` refetches.
    npmFlags = [ "--legacy-peer-deps" ];
  };

  # build:cli bundles the paseo-progress command into dist/; without it the
  # command can't find zod.
  progress = pkgs.buildNpmPackage {
    pname = "paseo-progress";
    version = "1.3.1";
    src = "${stevecastaneda}/progress";
    npmDepsHash = "sha256-3DuELcaYH+7J/et/fxmAWaE6CASWPtryH3Zaz6HbjJQ=";
    npmBuildScript = "build:cli";
    # npm's install step runs the package's postpack, which deletes dist/.
    installPhase = "cp -r . $out";
  };

  # Plugin ID (from each paseo-plugin.json) -> directory the daemon loads.
  # Chat Polish is not here: Paseo installs and updates it itself
  # (`paseo plugin install git:lthieu96/paseo-chat-polish`, then `plugin update`),
  # so its npm build does not need a hash bumped for every lockfile change.
  plugins = {
    progress = "${progress}";
    paseo-cafe = "${cafe}/plugin";
    lobby = github "linhmh8" "agent-lobby" "3bb39e70134cc790de8a99fa4602473643912698" "sha256-U8t7QZoGq2JM0ytMQObDLS5E1QirjsmPGeuE2tORYlo=";
    annotations = github "neunzig-zehn" "paseo-annotations" "b921586b52cc2f937cf7814efc83d106310824fe" "sha256-AabTyHZ2FOUYfXMP0pQl7tfAmw9h5VRx8VNxTrdwRQ4=";
    excalidraw = "${excalidraw}/lib/node_modules/paseo-excalidraw";
  };

  pluginSources = lib.mapAttrs (_: path: {
    source = "directory";
    path = "${path}";
  }) plugins;

  # Codex runs on the ChatGPT login; config.toml comes from ai-harnesses.
  providers.codex.enabled = true;

  # Research scouts use built-in web search. Keep the optional diagram
  # integration small so scouts never inherit the everyday connector catalog.
  providers.omp-research = {
    extends = "omp";
    label = "OMP Research";
    command = [ "omp" "--only-mcp=excalidraw" ];
    models = [
      {
        id = "openai-codex/gpt-6.2-sol";
        label = "GPT-6.2 Sol";
        isDefault = true;
        defaultThinkingOptionId = "medium";
      }
    ];
    options.smolModel = "openai-codex/gpt-6.2-sol";
  };

  # Plain Claude, started through claude-go (from ai-harnesses) so /model also
  # lists the OpenCode Go models. It keeps the claude.ai login.
  providers.claude.command = [ "claude-go" ];

  # claude-local (from ai-harnesses) in its three modes. Paseo passes the model
  # id as --model: claude-local turns "local" into the model the server serves.
  # Medium effort, as claude-local picks itself: Paseo's default for a model it
  # does not know is high, which doubled the local model's time on coding tasks.
  localModel = {
    id = "local";
    label = "Local model";
    isDefault = true;
    defaultThinkingOptionId = "medium";
  };
  # Local main agent that sends hard calls to Opus, or Opus main agent that gives
  # the work to local subagents. Opus has its full Claude id, so Paseo offers its
  # effort levels and default as for plain Claude.
  providers.claude-local = {
    extends = "claude";
    label = "Claude (local)";
    command = [ "claude-local" ];
    models = [
      (localModel // { label = "Local main"; })
      {
        id = "claude-opus-5-5";
        label = "Opus main";
      }
    ];
  };
  # Every agent local; Claude Haiku only for helper calls, WebSearch and safety checks.
  providers.claude-local-haiku = providers.claude-local // {
    label = "Claude (local + Haiku)";
    command = [
      "claude-local"
      "--no-opus"
    ];
    models = [ localModel ];
  };
  # Everything local, no Claude usage.
  providers.claude-offline = providers.claude-local-haiku // {
    label = "Claude (offline)";
    command = [
      "claude-local"
      "--offline"
    ];
  };

  # Restart the daemon service from home/default.nix if it is running.
  restartDaemon =
    if pkgs.stdenv.hostPlatform.isDarwin then
      ''
        if /bin/launchctl print "gui/$(id -u)/org.nix-community.home.paseo" >/dev/null 2>&1; then
          run /bin/launchctl kickstart -k "gui/$(id -u)/org.nix-community.home.paseo"
        fi''
    else
      "run ${config.systemd.user.systemctlPath} --user try-restart paseo.service";
in
{
  # The daemon owns config.json (app settings, Cafe installs), so merge our
  # network settings, plugins and providers into it instead of replacing the
  # file. Store-path plugins are ours, so drop any no longer listed.
  home.activation.paseoPlugins = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    config="$HOME/.paseo/config.json"
    current='{"version":1}'
    [ -f "$config" ] && current="$(cat "$config")"
    run mkdir -p "$HOME/.paseo"
    # Paseo lists only its built-in Claude models plus these, so add the OpenCode Go
    # models claude-go serves (as go-<id>). Offline or without the key, keep the last list.
    go_models="$(printf '%s' "$current" | ${pkgs.jq}/bin/jq -c '.agents.providers.claude.additionalModels // []')"
    go_key="$HOME/.config/creds/opencode.txt"
    if [ -r "$go_key" ] && go_list="$(${pkgs.curl}/bin/curl -fsS -m 10 \
        -H "Authorization: Bearer $(tr -d '\n' < "$go_key")" https://opencode.ai/inference/go/v1/models)"; then
      go_models="$(printf '%s' "$go_list" | ${pkgs.jq}/bin/jq -c '[.data[]
        | select(.type == "chat" and (.id | test("decision") | not))
        | {id: ("go-" + .id), label: ("Go: " + (.name // .id)), description: "OpenCode Go"}]')"
    fi
    printf '%s' "$current" \
      | ${pkgs.jq}/bin/jq --argjson goModels "$go_models" --argjson plugins ${lib.escapeShellArg (builtins.toJSON pluginSources)} \
          --argjson providers ${lib.escapeShellArg (builtins.toJSON providers)} \
          '.daemon.listen = "0.0.0.0:6767"
           | .daemon.hostnames = true
           | .pluginsEnabled = true
           | .plugins = ((.plugins // {})
               | with_entries(select(.value.path // "" | startswith("/nix/store/") | not)))
               + $plugins
           | .agents.providers = (.agents.providers // {}) + $providers
           ${lib.optionalString pkgs.stdenv.hostPlatform.isDarwin "| .agents.providers.pi.enabled = false"}
           | .agents.providers.claude.additionalModels = $goModels' \
      > "$config.tmp"
    # Plugin changes need a daemon restart (`paseo reload` skips them), so
    # restart only when the config changed to avoid killing agents every switch.
    if ! cmp -s "$config.tmp" "$config"; then
      run install -m 600 "$config.tmp" "$config"
      ${restartDaemon}
    fi
    rm "$config.tmp"

    # Link the paseo-progress skill where the plugin's Install skill button
    # would, to the exact path it checks, so each switch keeps the link current
    # and the panel sees it as installed. Leaves real folders alone.
    for skills in "$HOME/.agents/skills" "$HOME/.claude/skills" "$HOME/.codex/skills"; do
      link="$skills/paseo-progress"
      if [ -L "$link" ] || [ ! -e "$link" ]; then
        run mkdir -p "$skills"
        run ln -sfn "${progress}/skills/paseo-progress" "$link"
      fi
    done
  '';
}
