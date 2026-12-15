{ pkgs, ... }:
{
  programs.fish = {
    enable = true;
    # Disabled: Home Manager currently calls fish's removed
    # share/fish/tools/create_manpage_completions.py with fish 4.8.0.
    # Use vendor completions instead.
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
        # Pi's extensions saturate libuv's default 4 threads, so lookups of `pc` queue
        # past the 10 s connect timeout and local-model requests fail.
        set -lx UV_THREADPOOL_SIZE 64
        if isatty stdout
            command osc8wrap --scheme=nvim --no-symbol-links --no-resolve-basename -- pi $argv
        else
            command pi $argv
        end
      '';
      notes-sync = ''
        # single command to save notes to remote
        set -l notes_dir "$HOME/Documents/Notes"
        pushd $notes_dir >/dev/null
        git add -A
        if not git diff --cached --quiet
            git commit -m "notes"
        end
        git push
        popd >/dev/null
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

      # GCP
      # export PROD_GCP_KEY="/Users/illusion/.config/work/creds/edits_service_account_creds.json"
      # export STAGE_GCP_KEY="/Users/illusion/.config/work/creds/stage_gcp.json"
      # export CROSS_GCP_KEY="/Users/illusion/.config/work/creds/cross-accounts-service-account.json"
      # export GOOGLE_APPLICATION_CREDENTIALS=$CROSS_GCP_KEY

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
      alias geeqie="geeqie --disable-clutter"
      alias chutes="chutes-tui"
      alias easyeffects="QT_QPA_PLATFORM=xcb command easyeffects"
      alias monitor-off="XDG_RUNTIME_DIR=/run/user/\$(id -u) hyprctl --instance 0 dispatch dpms off"
      alias monitor-on="XDG_RUNTIME_DIR=/run/user/\$(id -u) hyprctl --instance 0 dispatch dpms on"


      # Use yazi from system path or homebrew path if available
      if type -q yazi
          alias fe="yazi"
      else if test -f /opt/homebrew/bin/yazi
          alias fe="/opt/homebrew/bin/yazi"
      end
      # alias cat=bat
      # Cloud SQL aliases (if cloud-sql-proxy is available)
      if type -q cloud-sql-proxy
          alias pdb="cloud-sql-proxy aftershoot-co:us-central1:editing-uploader -p 5434"
          alias sdb="cloud-sql-proxy aftershoot-stage:us-central1:aftershoot-stage-db -p 5436"
      end
      alias jbuild="cd ./secret/jarvis && cargo build --release && cd - && mv ./secret/jarvis/target/release/jarvis ."

      # Nvim configs
      # alias nvim="/Users/illusion/nvim/bin/nvim"
      alias nv="nvim -u ~/.config/nvim/init.lua"
      alias nvi="nvim -u ~/.config/nvim_dt/init.lua"
      alias nvrc="cd ~/.config/nvim && nv"

      # Game alias
      # Game alias - macOS specific path
      if test -f ~/Documents/Games/minecraft/TLauncher-2.885.jar
          alias minecraft="sudo java -jar ~/Documents/Games/minecraft/TLauncher-2.885.jar"
      end

      # Tmux envs
      # Platform-specific paths
      alias sessions="~/dotfiles/scripts/sessions.sh"
      alias cleanup-space="~/dotfiles/scripts/cleanup-space.sh"
      alias long_training_jobs="/Users/illusion/Documents/Work/Editing/DebugHelpers/long_training/long_training_jobs"
      alias gcp_stage="source /Users/illusion/.config/work/creds/gcp_stage.sh"
      alias gcp_prod="source /Users/illusion/.config/work/creds/gcp_prod.sh"

      starship init fish | source

      # Brew (macOS only)
      if test -f /opt/homebrew/bin/brew
          eval "$(/opt/homebrew/bin/brew shellenv)"
      else if test -f /usr/local/bin/brew
          eval "$(/usr/local/bin/brew shellenv)"
      end


      # zoxide
      zoxide init fish | source
      alias cd="z"

      # For vi key bindings in terminal
      fish_vi_key_bindings

      # Fix binding warning by using the new style for atuin
      # atuin
      atuin init fish --disable-up-arrow | source

      # Rust
      export PATH="$HOME/.cargo/bin:$PATH"

      # npm
      export PATH="$HOME/.npm-global/bin:$PATH"

      # Doom emacs
      export PATH="$HOME/.config/emacs/bin:$PATH"

      # opam configuration (platform specific)
      if test -f /Users/illusion/.opam/opam-init/init.fish
          source /Users/illusion/.opam/opam-init/init.fish > /dev/null 2> /dev/null; or true
      else if test -f ~/.opam/opam-init/init.fish
          source ~/.opam/opam-init/init.fish > /dev/null 2> /dev/null; or true
      end

      # GOLANG
      export GOPATH=$HOME/go
      export PATH="$GOPATH/bin:$PATH"
      # export GOTRACEBACK=all

      # Zellij (use $HOME for cross-platform compatibility)
      export ZELLIJ_CONFIG_DIR=$HOME/.config/zellij
      export ZELLIJ_CONFIG_FILE=$HOME/.config/zellij/config.kdl

      # vcpkg (platform specific)
      if test (uname) = "Darwin"
          export VCPKG_ROOT="/Users/illusion/Documents/Work/Editing/vcpkg"
          export PATH="$VCPKG_ROOT:$PATH"
          export CMAKE_TOOLCHAIN_FILE="$VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake"
          export CMAKE_MAKE_PROGRAM=/usr/bin/make
      else
          # Linux paths (adjust if needed)
          if test -d "$HOME/Documents/Work/Editing/vcpkg"
              export VCPKG_ROOT="$HOME/Documents/Work/Editing/vcpkg"
              export PATH="$VCPKG_ROOT:$PATH"
              export CMAKE_TOOLCHAIN_FILE="$VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake"
          end
          export CMAKE_MAKE_PROGRAM=/usr/bin/make
      end
      # export HOME_MANAGER_CONFIG="~/.config/nixpkgs/"

      # Generate a command for review; never execute it automatically.
      function _claude_fish
          set -l request (commandline | string collect)
          if test -n "$request"
              echo -n "⌛"
              commandline -f repaint
              set -l generated "$(claude -p --model haiku --tools "" --system-prompt 'Translate the request into a fish shell command for Linux. Output only the command, without Markdown fences or explanation. Do not execute anything.' "$request")"
              if test $status -eq 0; and test -n "$(string trim -- "$generated")"
                  commandline -r -- "$generated"
              end
              commandline -f repaint
          end
      end
      bind --mode insert \cx _claude_fish
      bind --mode default \cx _claude_fish



      # tmux fzf window
      # function tmux_fzf_window
      #     set -l window_list (tmux list-windows -F '#{window_index} #{window_name}')
      #     set -l window_index (echo "$window_list" | fzf | awk '{ print $1 }')
      #     tmux select-window -t $window_index
      # end

      # # Conda stuff
      #
      # # >>> conda initialize >>>
      # # !! Contents within this block are managed by 'conda init' !!
      # if test -f /Users/illusion/miniconda3/bin/conda
      #     eval /Users/illusion/miniconda3/bin/conda "shell.fish" "hook" $argv | source
      # else
      #     if test -f "/Users/illusion/miniconda3/etc/fish/conf.d/conda.fish"
      #         . "/Users/illusion/miniconda3/etc/fish/conf.d/conda.fish"
      #     else
      #         set -x PATH "/Users/illusion/miniconda3/bin" $PATH
      #     end
      # end
      # # <<< conda initialize <<<
      #
      # # conda deactivate
      # # conda activate
      #
      # set -x CONDA_PATH /data/miniconda3/bin/conda $HOME/miniconda3/bin/conda
      #
      # function conda
      #     echo "Lazy loading conda upon first invocation..."
      #     functions --erase conda
      #     for conda_path in $CONDA_PATH
      #         if test -f $conda_path
      #             echo "Using Conda installation found in $conda_path"
      #             eval $conda_path "shell.fish" "hook" | source
      #             conda $argv
      #             return
      #         end
      #     end
      #     echo "No conda installation found in $CONDA_PATH"
      # end
      #
      # function ce
      #     conda activate (conda info --envs \
      #         | grep -v '^#' \
      #         | grep -v '^Using Conda' \
      #         | grep -v '^Lazy loading' \
      #         | grep -v '^[[:space:]]*$' \
      #         | fzf \
      #         | awk '{print $1}')
      # end
      #
      # # Conda stuff end


      # API keys and endpoints
      # export OPENAI_API_BASE="http://100.95.18.138:42069/v1"
      export OPENAI_API_BASE="http://100.85.231.84:8080/api"
      export AIDER_MODEL="hf:Qwen/Qwen2.5-Coder-32B-Instruct"
      export GCM_MODEL="haiku"
      export OLLAMA_HOST="0.0.0.0"
      export SEARXNG_API_URL="http://raspberrypi:8081"

      # Safely load API keys if files exist
      if test -f $HOME/.config/creds/owui.txt
          export OPENAI_API_KEY="$(cat $HOME/.config/creds/owui.txt)"
      end
      if test -f $HOME/.config/creds/gemini.txt
          export GEMINI_API_KEY="$(cat $HOME/.config/creds/gemini.txt)"
      end
      if test -f $HOME/.config/creds/openrouter.txt
          export OPENROUTER_API_KEY="$(cat $HOME/.config/creds/openrouter.txt)"
      end
      if test -f $HOME/.config/creds/chutes.txt
          export CHUTES_API_KEY="$(cat $HOME/.config/creds/chutes.txt)"
      end
      if test -f $HOME/.config/creds/artificial-analysis.txt
          export ARTIFICIAL_ANALYSIS_API_KEY="$(cat $HOME/.config/creds/artificial-analysis.txt)"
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
      if test -f $HOME/.config/work/creds/linear.txt
          export LINEAR_API_KEY="$(cat $HOME/.config/work/creds/linear.txt)"
      end

      direnv hook fish | source
    '';
  };
}
