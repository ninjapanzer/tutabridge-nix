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
        # ninjapanzer fork, one commit ahead of upstream main: the send path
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
        # Drop the whole attribute once the sender change lands upstream and
        # the default rev is bumped past it.
        tutabridge-plaintext = pkgs.callPackage ./package.nix {
          owner = "ninjapanzer";
          version = "0.1.0-rc.9-sender-fidelity";
          rev = "c3121733c813214e8a15d8dda26d5694032145f9";
          hash = "sha256-XACHFmwnDz7oGXHbEU3rf2zC911ZxnC0KlxMLgYlB10=";
          # cargoHash is deliberately not overridden: Cargo.lock is
          # byte-identical to upstream rc.7's at this rev (checked against
          # both the previous pin and the package default).
        };
        default = tutabridge;
      });
    };
}
