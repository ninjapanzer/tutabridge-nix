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
        # Upstream's rc.3, built from the official Tuta SDK plus upstream's
        # own patch series (see package.nix), with one fork delta: an SDK
        # patch that encrypts default values, without which every send
        # fails with 500 (spartanz51/tutabridge#145). The delta goes away
        # when upstream releases the fix. Earlier deltas (plaintext MIME,
        # Reply-To passthrough, the SDK client-version bump, the 359 SDK)
        # are merged upstream.
        tutabridge = pkgs.callPackage ./package.nix { };

        # Names earlier versions of this flake used for fork builds. They
        # stay as aliases so a profile that installed one upgrades in place
        # instead of failing on a missing attribute.
        tutabridge-plaintext = tutabridge;
        tutabridge-honest = tutabridge;

        default = tutabridge;
      });
    };
}
