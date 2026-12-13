# tutabridge-nix

A Nix flake for [TutaBridge][tutabridge], the local IMAP/SMTP bridge for Tuta
mail. It builds the headless CLI daemon and the desktop app from upstream's
own source, as stable, release-candidate and nightly builds. This is a
community package: upstream does not maintain it, and bugs in the flake
belong here rather than upstream.

```sh
nix run github:ninjapanzer/tutabridge-nix#tutabridge-desktop   # the desktop app
nix run github:ninjapanzer/tutabridge-nix                       # the CLI daemon
```

The CLI signs in once and then serves IMAP and SMTP on 127.0.0.1, on ports
1143 and 1025 by default:

```sh
tutabridge init       # sign in to Tuta and keep the session
tutabridge            # run the bridge
tutabridge password   # the password your mail client uses for the bridge
```

The desktop app runs its own bridge and reads the same configuration, so it
uses the same ports: stop the CLI before starting the app.

## Packages

Each channel has three targets: the CLI, the desktop app, or both in one
profile entry.

| Channel | CLI | Desktop app | Both |
|---|---|---|---|
| stable | `tutabridge-cli` | `tutabridge-desktop` | `tutabridge-all` |
| release candidate | `tutabridge-cli-rc` | `tutabridge-desktop-rc` | `tutabridge-all-rc` |
| nightly | `tutabridge-cli-nightly` | `tutabridge-desktop-nightly` | `tutabridge-all-nightly` |

`default` is `tutabridge-cli`. `tutabridge`, `tutabridge-rc` and
`tutabridge-nightly` are the CLI too, and stay for profiles installed under
those names.

The three channels follow upstream's repository:

- **stable** is upstream's newest tag without `-rc`. Upstream has not tagged
  one yet, so until it does, stable builds the newest release candidate.
- **release candidate** is upstream's newest tag of any kind, so it never
  falls behind stable.
- **nightly** is the head of upstream's `develop` branch, versioned
  `<newest tag>-unstable-<date>`.

A job repins all three each night and commits the new pins once they build.
`pins.json` holds the pin each channel builds now.

## Installing

Into a profile:

```sh
nix profile add github:ninjapanzer/tutabridge-nix#tutabridge-all
```

In a NixOS or home-manager flake, add it as an input and take the package
you want:

```nix
{
  inputs.tutabridge-nix.url = "github:ninjapanzer/tutabridge-nix";

  # then, in a module:
  home.packages = [ inputs.tutabridge-nix.packages.x86_64-linux.tutabridge-desktop ];
}
```

## Running as a service

The flake has a home-manager module that runs the CLI as a systemd user
service. By default the bridge starts on demand: systemd listens on the
client ports, 1143 and 1025, and the first connection starts the bridge on
its own ports, 11143 and 11025, behind a proxy for each. A proxy exits after
10 idle minutes, and the bridge stops once both have.

```nix
{ inputs, ... }:
{
  imports = [ inputs.tutabridge-nix.homeManagerModules.default ];

  services.tutabridge.enable = true;
}
```

The bridge reads its ports from `~/.config/tutabridge/config.toml`, which
also holds the bridge password, so the module leaves that file alone. Set
`imap_port = 11143` and `smtp_port = 11025` there, and sign in once with
`tutabridge init` before the first connection.

| Option | Default | |
|---|---|---|
| `package` | `tutabridge-cli` | e.g. `packages.${system}.tutabridge-cli-rc` |
| `onDemand` | `true` | `false` starts the bridge with the session, on the client ports, and leaves `config.toml` at its defaults |
| `ports.imap`, `ports.smtp` | 1143, 1025 | the ports mail clients use |
| `bridgePorts.imap`, `bridgePorts.smtp` | 11143, 11025 | the bridge's own ports, with `onDemand` |
| `idleTimeout` | `10min` | how long a proxy waits before it exits |

## Platforms

| Platform | CLI | Desktop app |
|---|---|---|
| x86_64 Linux | built, tested and cached | built and cached |
| aarch64 Linux | not yet built | not yet built |
| aarch64 macOS | built and tested; cached on nights the build Mac is awake | not packaged; upstream ships a `.dmg` |

The CLI build runs upstream's test suite. The desktop app's build does not
repeat it, since the app runs the same bridge code.

## Binary cache

Builds for x86_64 Linux, and the macOS CLI, are pushed to the `ninjapanzer-cache`
Cachix cache,
and the flake names that cache in its `nixConfig`. Nix only takes that
setting from a user it trusts, either one in `trusted-users` or one who
accepts the flake's configuration when asked. Any other user compiles from
source, which takes several minutes for the CLI and longer for the desktop
app. To use the cache regardless:

```sh
cachix use ninjapanzer-cache
```

or, on NixOS:

```nix
nix.settings = {
  extra-substituters = [ "https://ninjapanzer-cache.cachix.org" ];
  extra-trusted-public-keys = [
    "ninjapanzer-cache.cachix.org-1:sPCdflcdjPe+rwBsCzY+JqlxIewhH9ktgAeYlbypj2w="
  ];
};
```

## How the build works

You can skip this section unless you are changing the flake.

TutaBridge's Rust crates depend on Tuta's SDK, which upstream generates from
an official Tuta release (the `tuta-repo` submodule) with its own patches
applied. Upstream's `scripts/sdk-prepare.py` drives git to do that, and a
source fetched by Nix has no `.git`, so `package.nix` repeats the same steps
on plain files: it applies `sdk/patches`, copies the exported paths to
`sdk/generated`, and fails the build unless the result matches the content
digest upstream recorded in `sdk/EXPECTED`. The SDK a Nix build uses is
therefore the one upstream's script produces, or there is no build.

`desktop.nix` builds the Tauri app from the same pin, reusing the CLI
package's source, SDK preparation and vendored crates. It builds the React
frontend first, then the app, and installs the binary with its desktop entry
and icons. The app's in-app updater leaves a Nix install alone: on Linux it
only replaces an AppImage.

Each pin in `pins.json` carries three hashes: the source, the vendored Cargo
dependencies and the frontend's npm dependencies. `scripts/update-pins`
computes any that a pin lacks by building with a placeholder hash and
reading the hash Nix reports. `scripts/cron` runs it nightly from a CronJob
(`deploy/k8s`), builds what moved, pushes it to the cache, and only then
commits the new pins. Every push to this repository is then checked on
builds.sr.ht: `main` is mirrored to GitHub only when every x86_64 Linux
target of that commit is already in the cache. A change pushed by hand is
built and cached first with `nix develop -c scripts/cron backfill`.

## License

GPL-3.0-or-later, the same as TutaBridge.

## References

- **TutaBridge**: https://github.com/spartanz51/tutabridge
- **This flake**: https://git.sr.ht/~ninjapanzer/tutabridge-nix, mirrored to
  https://github.com/ninjapanzer/tutabridge-nix
- **ninjapanzer-cache**: https://ninjapanzer-cache.cachix.org
- **Builds**: https://builds.sr.ht/~ninjapanzer/tutabridge-nix/commits/main

[tutabridge]: https://github.com/spartanz51/tutabridge
