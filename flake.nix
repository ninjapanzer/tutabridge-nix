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
        # ninjapanzer fork, two commits ahead of upstream main. The send path
        # takes the submission's own `From:` (when the account has that
        # address as an enabled alias) and its `Reply-To`, instead of
        # hardcoding the bridge account and an empty reply-to. Without it a
        # `git send-email` series reaches a list archive attributed to the
        # bridge address rather than the sender's own.
        #
        # The attribute keeps the `-plaintext` name so the installed profile
        # entry does not have to be removed and re-added; the plaintext-MIME
        # change it was originally created for is merged upstream now and is
        # in this rev by inheritance, not as a delta.
        #
        # The second delta is the vendored Tuta SDK: it now reports client
        # version 359.260904.0. Tuta refuses anything below major 357 with
        # 474 InvalidSoftwareVersionError, which makes login impossible on
        # the default rev. Drops out once that bump lands upstream too.
        #
        # Drop the whole attribute once the sender change lands upstream and
        # the default rev is bumped past it.
        tutabridge-plaintext = pkgs.callPackage ./package.nix {
          owner = "ninjapanzer";
          version = "0.1.0-rc.11";
          rev = "65e7750b3ffe7d5d1dbd68ffa3a421f972c0f667";
          hash = "sha256-Ss5C1OUgvi3RceKkxUOGjaCgl8cZxPicdi5QjR2Rd/8=";
          # The SDK bump changes three path-dependency versions in
          # Cargo.lock, and the vendor derivation hashes Cargo.lock itself,
          # so cargoHash must be overridden here even though no registry
          # dependency moved.
          cargoHash = "sha256-0fhUrYG4agG1NuSCMC6DB4ZSpiy/Z/ZXGkmZ5kL4ohE=";
        };
        default = tutabridge;
      });
    };
}
