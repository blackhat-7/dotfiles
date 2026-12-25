{ fetchurl, runCommand, xz }:

# Use Blender's Linux build for precompiled OptiX kernels and the host NVIDIA driver.
let
  version = "5.2.6";
  src = fetchurl {
    name = "blender-${version}.tar.xz";
    url = "https://download.blender.org/release/Blender5.2/blender-${version}-linux-x64.tar.xz";
    hash = "sha256-y0a0o/LLAz5KGBPQJMpbGEvYc4GU5ayo5tMTzYpM3k4=";
  };
in
runCommand "blender-${version}" { nativeBuildInputs = [ xz ]; } ''
  mkdir -p "$out"/{bin,opt/blender,share/applications,share/icons/hicolor/scalable/apps}
  cd "$out/opt/blender"
  tar -xJf ${src} --strip-components=1
  ln -s "$PWD/blender" "$out/bin/blender"
  cp blender.desktop "$out/share/applications/"
  cp blender.svg "$out/share/icons/hicolor/scalable/apps/"
''
