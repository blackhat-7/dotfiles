{ lib, stdenv, buildGoModule, writeShellScript, coreutils, jq, procps }:
let
  client = buildGoModule {
    name = "sudo-approve-client";
    src = ./client;
    vendorHash = null;
  };
  tools = [ coreutils jq ] ++ lib.optional stdenv.hostPlatform.isLinux procps;
in
{
  inherit client;
  helper = writeShellScript "sudo-approve" ''
    export PATH=${lib.makeBinPath tools}${lib.optionalString stdenv.hostPlatform.isDarwin ":/bin"}
    APPROVE_CLIENT=${client}/bin/client
    ${builtins.readFile ./sudo-approve}
  '';
}
