{ ... }: {
  homebrew = {
    enable = true;
    global.autoUpdate = true;
    onActivation.autoUpdate = false;
    onActivation.upgrade = false;
    taps = [
      "stablyai/orca"
    ];
    brews = [
      "atuin"
    ];
    casks = [
      "zen"
      "docker-desktop"
      "linear"
      "wine-stable"
      "zed"
      "kitty"
      "chatgpt"
      "stablyai/orca/orca"
      "t3-code"
      "superwhisper"
      "discord"
    ];
  };
}
