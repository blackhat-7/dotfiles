{ pkgs, ... }: {
  programs.fish = {
    enable = true;
    plugins = [
      {
        name = "nvm";
        src = pkgs.fishPlugins.nvm.src;
      }
    ];
    # Disabled: Home Manager currently calls fish's removed
    # share/fish/tools/create_manpage_completions.py with fish 4.8.0.
    # Program-specific integrations below (carapace, nix-index, etc.) still work.
    generateCompletions = false;
    functions = {
      # Interactive `claude` runs through claude-go so /model lists the OpenCode Go
      # models. One-shot (-p) and piped calls stay on the real binary.
      claude = ''
        if isatty stdout; and not contains -- -p $argv; and not contains -- --print $argv
          claude-go $argv
        else
          command claude $argv
        end
      '';
      # Tailscale CLI for the second tailscaled (work tailnet, userspace mode).
      ts-work = ''
        tailscale --socket=$HOME/.local/state/tailscale-work/tailscaled.sock $argv
      '';
        gcm = ''
          # 1. Stage all changes
          echo "➕ Staging all changes..."
          git add -A

          # 2. Check for staged changes
          set -l diff_output (git diff --cached)

          if test -z "$diff_output"
              echo "🚫 No changes found to commit."
              return 1
          end

          # 3. Inform user
          echo "🤖 Generating commit message..."

          # 4. Construct the prompt
          set -l system_prompt "You write git commit messages. Reply with only the commit message text: one line, conventional commit format (type: subject), imperative mood, under 200 chars. No code fences, no quotes, no explanation, no trailers, no Co-Authored-By line."
          set -l prompt "Generate a commit message for this diff:
          $diff_output"

          # 5. Call claude, skipping everything a one-shot completion cannot use:
          # MCP servers, skills, tools, session files, the default Claude Code preset,
          # extended thinking (~5s), and telemetry/connector fetches (~1s).
          if test -z "$GCM_MODEL"
              echo "❌ GCM_MODEL is not set."
              return 1
          end

          set -l ai_msg (printf "%s\n" "$prompt" | MAX_THINKING_TOKENS=0 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 claude -p --model "$GCM_MODEL" --system-prompt "$system_prompt" --settings '{"includeCoAuthoredBy":false}' --strict-mcp-config --disable-slash-commands --no-session-persistence --tools "")

          # claude reports failures (bad model, auth) on stdout and they would
          # otherwise sail through as the commit message.
          if test $status -ne 0
              echo "❌ claude failed: $ai_msg"
              return 1
          end

          # 6. Process the output
          if test -n "$ai_msg"
              # Remove <think>...</think> blocks using regex
              # We use "" for the empty string replacement
              set ai_msg (string replace -r -a '(?s)<think>.*?</think>' "" "$ai_msg")

              # Trim surrounding whitespace and stray backticks/quotes
              set ai_msg (string trim --chars '`" ' "$ai_msg")
              
              # Escape double quotes to ensure the command is valid
              set -l escaped_msg (string replace -a '"' '\"' "$ai_msg")
              
              # Replace 'gcm' with the final git command
              commandline -r "git commit -m \"$escaped_msg\""
          else
              echo "❌ Failed to generate message."
              return 1
          end
        '';
        ocn = ''
          set -l cmd "osc8wrap --scheme=nvim --no-symbol-links --no-resolve-basename -- opencode"

          if test (count $argv) -gt 0
              set cmd "$cmd "(string join ' ' (string escape -- $argv))
          end

          if set -q TMUX
              tmux new-window -n opencode -c "$PWD" "$cmd"
          else
              eval $cmd
          end
        '';
        pi = ''
          if isatty stdout
              command osc8wrap --scheme=nvim --no-symbol-links --no-resolve-basename -- pi $argv
          else
              command pi $argv
          end
        '';
    };
    shellInit = ''
if status is-interactive
    # Commands to run in interactive sessions can go here
end

# exports

export FZF_DEFAULT_OPS="--extended"
export FZF_DEFAULT_COMMAND="fd --type f"
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export HOMEBREW_NO_AUTO_UPDATE=1
export PATH="/usr/local/sbin:$PATH"
export PATH="/usr/bin:$PATH"
export PATH="$HOME/.local/bin:$PATH"

export EDITOR='nvim'
export LD_LIBRARY_PATH="/usr/local/opt/gettext/lib:$LD_LIBRARY_PATH"


# Aliases

alias zshconfig="nvim ~/.zshrc"
alias ohmyzsh="nvim ~/.oh-my-zsh"
alias push="git add -A && git commit -m 'Update' && git push"
alias work="cd ~/Documents/Work/"
alias rc="cd ~/Documents/randomCodes/"
alias mis="cd ~/Documents/Work/MIS/"
alias todo="cd ~/Documents/Work/todos"
alias kb="uv run ~/Documents/Notes/kanban.py"
alias nve="nvim ~/Documents/Notes/Everyday.md"
alias editing="cd ~/Documents/Work/Editing/"
alias ep="editing && cd Editing-Preprocesser"
alias et="editing && cd Editing-Trainer"
alias dh="editing && cd EditingDebugHelper"
alias sc="editing && cd Scripts"
alias ms="editing && cd DebugHelpers/model_sharing"
alias fishrc="nv ~/.config/fish/config.fish"
alias source_fishrc="source ~/.config/fish/config.fish"
alias ls="lsd"
alias l="ls"
alias snp="/Users/illusion/Documents/randomCodes/snippets/snippets.sh"
alias aseprite="/Users/illusion/Documents/Hobby/source/aseprite/build/bin/aseprite"
alias fe="/opt/homebrew/bin/yazi"
alias pdb="cloud-sql-proxy aftershoot-co:us-central1:editing-uploader -p 5434"
alias sdb="cloud-sql-proxy aftershoot-stage:us-central1:aftershoot-stage-db -p 5436"
alias jbuild="cd ./secret/jarvis && cargo build --release && cd - && mv ./secret/jarvis/target/release/jarvis ."
alias initflake="~/dotfiles/scripts/init-direnv-flake.sh"
alias cleanup-space="~/dotfiles/scripts/cleanup-space.sh"
alias chutes="chutes-tui"
# Restart the Paseo daemon (launchd agent) to run a freshly updated app.
alias paseo-restart="launchctl kickstart -k gui/(id -u)/org.nix-community.home.paseo"

# Nvim configs
alias nv="nvim -u ~/.config/nvim/init.lua"
alias nvi="nvim -u ~/.config/nvim_dt/init.lua"
alias nvrc="cd ~/.config/nvim && nv"

# Game alias
alias minecraft="sudo java -jar ~/Documents/Games/minecraft/TLauncher-2.885.jar"

# Tmux envs
alias sessions="~/dotfiles/scripts/sessions.sh"
alias long_training_jobs="/Users/illusion/Documents/Work/Editing/DebugHelpers/long_training/long_training_jobs"
alias gcp_stage="source /Users/illusion/.config/work/creds/gcp_stage.sh"
alias gcp_prod="source /Users/illusion/.config/work/creds/gcp_prod.sh"

starship init fish | source

# Brew
eval "$(/opt/homebrew/bin/brew shellenv)"


# zoxide
zoxide init fish | source
alias cd="z"

# For vi key bindings in terminal
fish_vi_key_bindings

# atuin
atuin init fish | source

# carapace
set -Ux CARAPACE_BRIDGES 'zsh,fish,bash,inshellisense'
carapace _carapace | source

# Rust
export PATH="$HOME/.cargo/bin:$PATH"

# npm
export PATH="$HOME/.npm-global/bin:$PATH"

# Doom emacs
export PATH="$HOME/.config/emacs/bin:$PATH"

# opam configuration
source /Users/illusion/.opam/opam-init/init.fish > /dev/null 2> /dev/null; or true

# GOLANG
export GOPATH=$HOME/go
export PATH="$GOPATH/bin:$PATH"

# Zellij
export ZELLIJ_CONFIG_DIR=/Users/illusion/.config/zellij
export ZELLIJ_CONFIG_FILE=/Users/illusion/.config/zellij/config.kdl

# vcpkg
export VCPKG_ROOT="/Users/illusion/Documents/Work/Editing/vcpkg"
export PATH="$VCPKG_ROOT:$PATH"
export CMAKE_TOOLCHAIN_FILE="$VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake"
export CMAKE_MAKE_PROGRAM=/usr/bin/make

# Natural language to command via Claude Code
function _claude_fish
    set -l request (commandline | string collect)
    if test -n "$request"
        echo -n "⌛"
        commandline -f repaint
        set -l generated "$(claude -p --model haiku --tools "" --system-prompt 'Translate the request into a fish shell command for macOS. Output only the command, without Markdown fences or explanation. Do not execute anything.' "$request")"
        if test $status -eq 0; and test -n "$(string trim -- "$generated")"
            commandline -r -- "$generated"
        end
        commandline -f repaint
    end
end
bind -M insert \cx _claude_fish

export OPENAI_API_BASE="http://100.85.231.84:8080/api"
export AIDER_MODEL="hf:Qwen/Qwen2.5-Coder-32B-Instruct"
export GCM_MODEL="haiku"
export OPENAI_API_KEY="$(cat $HOME/.config/creds/owui.txt)"
export GEMINI_API_KEY="$(cat $HOME/.config/creds/gemini.txt)"
export OLLAMA_HOST="0.0.0.0"
export SEARXNG_API_URL="http://135.181.228.158:9000"
export OPENROUTER_API_KEY="$(cat $HOME/.config/creds/openrouter.txt)"
if test -f $HOME/.config/creds/chutes.txt
    export CHUTES_API_KEY="$(cat $HOME/.config/creds/chutes.txt)"
end
if test -f $HOME/.config/creds/artificial-analysis.txt
    export ARTIFICIAL_ANALYSIS_API_KEY="$(cat $HOME/.config/creds/artificial-analysis.txt)"
end
if test -f $HOME/.config/work/creds/linear.txt
    export LINEAR_API_KEY="$(cat $HOME/.config/work/creds/linear.txt)"
end
if test -f $HOME/.config/creds/huggingface.txt
    export HF_TOKEN="$(cat $HOME/.config/creds/huggingface.txt)"
end
if test -f $HOME/.config/creds/reddit_id.txt
    export REDDIT_CLIENT_ID="$(cat $HOME/.config/creds/reddit_id.txt)"
end
if test -f $HOME/.config/creds/reddit_secret.txt
    export REDDIT_CLIENT_SECRET="$(cat $HOME/.config/creds/reddit_secret.txt)"
end
if test -f $HOME/.config/work/creds/aftershoot-mcp.txt
    export AFTERSHOOT_MCP_API_KEY="$(cat $HOME/.config/work/creds/aftershoot-mcp.txt)"
end

direnv hook fish | source
    '';
  };
}
