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
        # ninjapanzer fork, one commit ahead of upstream main: the vendored
        # Tuta SDK reports client version 359.260904.0. Tuta refuses anything
        # below major 357 with 474 InvalidSoftwareVersionError, so the default
        # rev cannot log in at all.
        #
        # The attribute keeps the `-plaintext` name so the installed profile
        # entry does not have to be removed and re-added. Both changes it was
        # originally created for -- plaintext MIME delivery, and the sender /
        # Reply-To passthrough -- are merged upstream now and arrive by
        # inheritance rather than as deltas.
        #
        # Drop the whole attribute once the SDK bump lands upstream
        # (spartanz51/tutabridge#38) and the default rev is bumped past it.
        tutabridge-plaintext = pkgs.callPackage ./package.nix {
          owner = "ninjapanzer";
          version = "0.1.0-rc.11";
          rev = "4882b241e03860bd84bc0f450317b0a5e7c2ce21";
          hash = "sha256-QNdg0+viV6YJjiGQINf8IZuDXU+AdNcCzVQpziqROE8=";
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
