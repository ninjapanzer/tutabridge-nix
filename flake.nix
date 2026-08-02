{
  description = "TutaBridge — local IMAP/SMTP bridge for Tuta mail (headless CLI)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  nixConfig = {
    extra-substituters = [ "https://ninjapanzer-cache.cachix.org" ];
    extra-trusted-public-keys = [
      "ninjapanzer-cache.cachix.org-1:sPCdflcdjPe+rwBsCzY+JqlxIewhH9ktgAeYlbypj2w="
    ];
  };

  outputs =
    { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: rec {
        tutabridge = pkgs.callPackage ./package.nix { };
        # ninjapanzer fork with the plaintext-MIME change (pending upstream
        # PR): per-send SendDraftData.plaintext + multipart/alternative
        # (text/plain + text/html) IMAP rendering. Drop once merged upstream
        # and the default rev is bumped.
        tutabridge-plaintext = pkgs.callPackage ./package.nix {
          owner = "ninjapanzer";
          version = "0.1.0-rc.7-plaintext-mime";
          rev = "baf8eee9b0c86c38605fb6e017f9edaeb20037a4";
          hash = "sha256-CJKWpn1P31FB0VhSPFbfuRZiB/Orghkwd5ze0c35LIc=";
        };
        default = tutabridge;
      });
    };
}
