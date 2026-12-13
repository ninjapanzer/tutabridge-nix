# SPDX-License-Identifier: GPL-3.0-or-later
# The Tauri desktop app (src-tauri, `tutabridge-gui`), built from the same
# pin as the CLI: the CLI package with the same source, SDK preparation and
# vendored crates (one Cargo.lock for the workspace), and the GUI's build in
# place of the CLI's. As upstream's tutabridge-desktop-git PKGBUILD does:
# the React frontend in ui/ (tauri.conf.json's beforeBuildCommand runs
# `npm run build`), then the app with tauri's custom protocol, installed by
# nixpkgs' tauri hook from the .deb tauri bundles, with its .desktop entry
# and icons.
#
# The in-app updater leaves this alone: on Linux it only replaces an
# AppImage (src-tauri/src/update.rs, self_updating).
{
  lib,
  tutabridge,
  npmDepsHash,
  cargo-tauri,
  nodejs,
  npmHooks,
  fetchNpmDeps,
  wrapGAppsHook3,
  webkitgtk_4_1,
  gtk3,
  glib-networking,
  libayatana-appindicator,
  openssl,
  dbus,
}:

tutabridge.overrideAttrs (old: {
  pname = "tutabridge-desktop";

  npmDeps = fetchNpmDeps {
    name = "tutabridge-desktop-${old.version}-npm-deps";
    src = "${old.src}/ui";
    hash = npmDepsHash;
  };
  npmRoot = "ui";

  # The tauri hook goes first: buildRustPackage's cargo hooks, already in
  # old.nativeBuildInputs, take the build and install phases unless the
  # tauri hook has set dontCargoBuild and dontCargoInstall before they load.
  nativeBuildInputs = [ cargo-tauri.hook ] ++ old.nativeBuildInputs ++ [
    nodejs
    npmHooks.npmConfigHook
    wrapGAppsHook3
  ];

  buildInputs = [
    dbus
    webkitgtk_4_1
    gtk3
    glib-networking
    libayatana-appindicator
    openssl
  ];

  # The CLI's flags name its own crate; tauri builds src-tauri's.
  cargoBuildFlags = [ ];
  buildAndTestSubdir = "src-tauri";

  # The frontend is built here, as the PKGBUILD does, and tauri.conf.json's
  # beforeBuildCommand (`cd ../ui && npm run build`) is blanked: tauri runs
  # it from a directory where ../ui does not exist.
  preBuild = (old.preBuild or "") + ''
    (cd ui && npm run build)
  '';
  tauriBuildFlags = [
    "--config"
    (builtins.toJSON { build.beforeBuildCommand = ""; })
  ];

  # The CLI package runs the bridge's tests against the same source.
  doCheck = false;

  meta = old.meta // {
    description = "Local IMAP/SMTP bridge for Tuta encrypted email (desktop app)";
    mainProgram = "tutabridge-gui";
    platforms = lib.platforms.linux;
  };
})
