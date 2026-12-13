# SPDX-License-Identifier: GPL-3.0-or-later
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
      # aarch64-darwin matches upstream, which ships macOS on Apple Silicon only.
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      # Three channels, repinned nightly by scripts/update-pins (scripts/cron, from
      # the CronJob in deploy/k8s):
      #   stable   upstream's newest tag without -rc, or null if there is none
      #   rc       upstream's newest tag of all, release candidates included
      #   nightly  the head of upstream's develop branch
      pins = builtins.fromJSON (builtins.readFile ./pins.json);
    in
    {
      packages = forAllSystems (
        pkgs:
        let
          build = pin: pkgs.callPackage ./package.nix { inherit (pin) version rev hash cargoHash; };
          desktop =
            pin:
            pkgs.callPackage ./desktop.nix {
              tutabridge = build pin;
              inherit (pin) npmDepsHash;
            };
          stable = if pins.stable == null then pins.rc else pins.stable;
        in
        rec {
          tutabridge-rc = build pins.rc;
          tutabridge-nightly = build pins.nightly;

          # Until upstream tags a release without -rc, the default is the
          # rc build.
          tutabridge = build stable;

          # Names earlier versions of this flake used for fork builds. They
          # stay as aliases so a profile that installed one upgrades in place
          # instead of failing on a missing attribute.
          tutabridge-plaintext = tutabridge;
          tutabridge-honest = tutabridge;

          default = tutabridge;
        }
        // nixpkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          # The desktop app, Linux only: upstream ships macOS as a .dmg.
          tutabridge-desktop = desktop stable;
          tutabridge-desktop-rc = desktop pins.rc;
          tutabridge-desktop-nightly = desktop pins.nightly;
        }
      );

      # What scripts/cron needs, from the locked nixpkgs: `nix develop -c scripts/cron update`.
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = with pkgs; [ cachix curl git jq openssh ];
        };
      });
    };
}
