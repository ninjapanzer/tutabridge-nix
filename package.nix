{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  perl,
  dbus,
  # Source overrides — defaults build upstream; pass the ninjapanzer fork's
  # coordinates to build a pending-PR variant (see flake.nix).
  owner ? "spartanz51",
  version ? "v0.1.0-rc.11",
  rev ? "a830bfc286f64321ff947916de3d4ad93dddf4ec",
  hash ? "sha256-69GdYERW0cCopHRgfS0FpTwbImrSDEXOVkdRGQ+HgXE=",
  # Same Cargo.lock as upstream unless the fork touches dependencies.
  cargoHash ? "sha256-uzVMD/4JU13cjOA97ETM/V2D+g5JzcqRa5teJVJzqA8=",
}:

rustPlatform.buildRustPackage {
  pname = "tutabridge";
  inherit version cargoHash;

  src = fetchFromGitHub {
    inherit owner rev hash;
    repo = "tutabridge";
    # tuta-repo submodule carries the vendored tuta-sdk path dependency
    fetchSubmodules = true;
  };

  nativeBuildInputs = [
    pkg-config
    # bundled-sqlcipher-vendored-openssl builds OpenSSL from source
    perl
  ];

  buildInputs = [
    # libdbus-sys, via the keyring crate's Secret Service backend
    dbus
  ];

  # Build only the headless CLI. The workspace also contains the Tauri GUI
  # (src-tauri), which needs webkitgtk and a frontend bundle.
  cargoBuildFlags = [ "--package" "tutabridge" ];
  cargoTestFlags = [ "--package" "tutabridge" "--package" "tutabridge-core" ];

  meta = {
    description = "Local IMAP/SMTP bridge for Tuta encrypted email (headless CLI)";
    homepage = "https://github.com/spartanz51/tutabridge";
    license = lib.licenses.gpl3Plus;
    mainProgram = "tutabridge";
    platforms = lib.platforms.linux;
  };
}
