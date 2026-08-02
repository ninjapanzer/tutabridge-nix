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
          rev = "b599dc3e57d09ed14a18bd00c1c71699083b9c36";
          hash = "sha256-XDG9+3tLvfMt+x1wDSLOGwtjvrfJByw6qWDQ7aUAzNU=";
        };
        default = tutabridge;
      });
    };
}
