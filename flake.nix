# SPDX-License-Identifier: GPL-3.0-or-later
{
  description = "TutaBridge, a local IMAP/SMTP bridge for Tuta mail: the headless CLI and the desktop app, as stable, release-candidate and nightly builds";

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
          inherit (nixpkgs) lib;
          linux = pkgs.stdenv.hostPlatform.isLinux;

          cli = pin: pkgs.callPackage ./package.nix { inherit (pin) version rev hash cargoHash; };
          desktop =
            pin:
            pkgs.callPackage ./desktop.nix {
              tutabridge = cli pin;
              inherit (pin) npmDepsHash;
            };
          # Both in one profile entry: tutabridge and tutabridge-gui on PATH,
          # the desktop entry and icons under share.
          all =
            pin:
            pkgs.symlinkJoin {
              name = "tutabridge-all-${pin.version}";
              paths = [
                (cli pin)
                (desktop pin)
              ];
              meta = (desktop pin).meta // {
                description = "Local IMAP/SMTP bridge for Tuta encrypted email (CLI and desktop app)";
              };
            };

          # Until upstream tags a release without -rc, stable builds the rc pin.
          channels = {
            "" = if pins.stable == null then pins.rc else pins.stable;
            "-rc" = pins.rc;
            "-nightly" = pins.nightly;
          };

          # For each channel suffix: tutabridge-cli<s>, and on Linux
          # tutabridge-desktop<s> and tutabridge-all<s>.
          targets = lib.concatMapAttrs (
            s: pin:
            {
              "tutabridge-cli${s}" = cli pin;
              "tutabridge${s}" = cli pin;
            }
            // lib.optionalAttrs linux {
              "tutabridge-desktop${s}" = desktop pin;
              "tutabridge-all${s}" = all pin;
            }
          ) channels;
        in
        targets
        // {
          default = targets.tutabridge-cli;

          # Names earlier versions of this flake used for fork builds. They
          # stay as aliases so a profile that installed one upgrades in place
          # instead of failing on a missing attribute.
          tutabridge-plaintext = targets.tutabridge-cli;
          tutabridge-honest = targets.tutabridge-cli;
        }
      );

      # TutaBridge as a systemd user service: `services.tutabridge.enable = true;`
      # (hm-module.nix has the options).
      homeManagerModules = rec {
        tutabridge = import ./hm-module.nix self;
        default = tutabridge;
      };

      # What scripts/cron needs, from the locked nixpkgs: `nix develop -c scripts/cron update`.
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = with pkgs; [ cachix curl git jq openssh ];
        };
      });
    };
}
